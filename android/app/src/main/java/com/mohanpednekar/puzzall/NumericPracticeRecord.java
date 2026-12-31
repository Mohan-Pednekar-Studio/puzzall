package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;

/** Puzzall-only input replay envelope. This app never imports another product's record. */
final class NumericPracticeRecord {
    final NumericPracticeFamily family;
    final String band,seed;
    private final Integer[] entries;
    private NumericPracticeRecord(NumericPracticeFamily family,String band,String seed,Integer[] values) {
        if(family==null||!family.supports(band)||values==null||!family.validCount(band,values.length))
            throw new IllegalArgumentException("Invalid record band/size");
        NumericPracticeWire.requireSeed(seed);
        entries=values.clone();
        for(Integer v:entries) if(v!=null&&(v<family.minSymbol()||v>family.maxSymbol(entries.length))) throw new IllegalArgumentException("Invalid entry");
        this.family=family;this.band=band;this.seed=seed;
    }
    static NumericPracticeRecord from(NumericPracticeSession session) {
        return new NumericPracticeRecord(session.board.family,session.board.band,session.board.seed,session.entries());
    }
    Integer[] entries() { return entries.clone(); }
    NumericPracticeSession restore(NumericPracticeWire wire) throws Exception {
        if(wire.family!=family)throw new IllegalArgumentException("Record family mismatch");
        NumericPracticeSession s=NumericPracticeSession.reopen(wire,band,seed,entries());
        if(!equals(from(s))) throw new IllegalStateException("Replay changed record identity");
        return s;
    }
    byte[] encode() {
        StringBuilder b=new StringBuilder(family.recordHeader).append('\n').append(family.wireName).append('\n')
            .append(NumericPracticeWire.RECIPE).append('\n').append(band).append('\n').append(seed).append('\n');
        for(int i=0;i<entries.length;i++) { if(i>0)b.append(',');b.append(entries[i]==null?"-":entries[i].toString()); }
        String body=b.append('\n').toString();
        byte[] bytes=(body+"sha256:"+checksum(body)+"\n").getBytes(StandardCharsets.US_ASCII);
        if(bytes.length>family.maxBytes)throw new IllegalStateException("Record too large");return bytes;
    }
    static NumericPracticeRecord decode(NumericPracticeFamily family,byte[] bytes) {
        if(bytes==null||bytes.length==0||bytes.length>family.maxBytes) throw new IllegalArgumentException("Invalid record length");
        byte[] copy=bytes.clone();String[] lines=new String(copy,StandardCharsets.US_ASCII).split("\n",-1);
        if(lines.length!=8||!family.recordHeader.equals(lines[0])||!family.wireName.equals(lines[1])||
            !Integer.toString(NumericPracticeWire.RECIPE).equals(lines[2])||!lines[6].matches("sha256:[0-9a-f]{64}")||!lines[7].isEmpty())
            throw new IllegalArgumentException("Invalid local record format");
        String[] tokens=lines[5].split(",",-1);Integer[] values=new Integer[tokens.length];
        for(int i=0;i<tokens.length;i++) {
            if("-".equals(tokens[i]))continue;
            if(!tokens[i].matches(family==NumericPracticeFamily.BINARY?"[01]":"[1-9]|[1-3][0-9]"))throw new IllegalArgumentException("Noncanonical cell value");
            values[i]=Integer.parseInt(tokens[i]);
        }
        NumericPracticeRecord r=new NumericPracticeRecord(family,lines[3],lines[4],values);
        if(!Arrays.equals(copy,r.encode()))throw new IllegalArgumentException("Corrupt or noncanonical local record");return r;
    }
    private static String checksum(String body) {
        try {
            byte[] hash=MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.US_ASCII));
            StringBuilder out=new StringBuilder(64);
            for(byte b:hash){out.append(Character.forDigit((b&255)>>>4,16));out.append(Character.forDigit(b&15,16));}
            return out.toString();
        } catch(NoSuchAlgorithmException impossible){throw new IllegalStateException("Missing SHA-256",impossible);}
    }
    @Override public boolean equals(Object o){return o instanceof NumericPracticeRecord&&Arrays.equals(encode(),((NumericPracticeRecord)o).encode());}
    @Override public int hashCode(){return Arrays.hashCode(encode());}
}
