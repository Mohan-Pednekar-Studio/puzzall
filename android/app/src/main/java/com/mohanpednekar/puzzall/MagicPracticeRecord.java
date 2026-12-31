package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;

/** Puzzall-only input replay envelope. This app never imports another product's record. */
final class MagicPracticeRecord {
    static final int MAX_BYTES=256;
    static final String FILE_NAME="puzzall-magic-practice-v1";
    private static final String HEADER="PUZZALL-MAGIC/1";
    final String band,seed;
    private final Integer[] entries;
    private MagicPracticeRecord(String band,String seed,Integer[] values) {
        if(!MagicPracticeWire.supports(band)||values==null||!MagicPracticeWire.validCount(values.length))
            throw new IllegalArgumentException("Invalid record band/size");
        MagicPracticeWire.requireSeed(seed);
        entries=values.clone();
        for(Integer v:entries) if(v!=null&&(v<1||v>entries.length)) throw new IllegalArgumentException("Invalid entry");
        this.band=band;this.seed=seed;
    }
    static MagicPracticeRecord from(MagicPracticeSession session) {
        return new MagicPracticeRecord(session.board.band,session.board.seed,session.entries());
    }
    Integer[] entries() { return entries.clone(); }
    MagicPracticeSession restore(MagicPracticeWire wire) throws Exception {
        MagicPracticeSession s=MagicPracticeSession.reopen(wire,band,seed,entries());
        if(!equals(from(s))) throw new IllegalStateException("Replay changed record identity");
        return s;
    }
    byte[] encode() {
        StringBuilder b=new StringBuilder(HEADER).append('\n').append(MagicPracticeWire.FAMILY).append('\n')
            .append(MagicPracticeWire.RECIPE).append('\n').append(band).append('\n').append(seed).append('\n');
        for(int i=0;i<entries.length;i++) { if(i>0)b.append(',');b.append(entries[i]==null?"-":entries[i].toString()); }
        String body=b.append('\n').toString();
        byte[] bytes=(body+"sha256:"+checksum(body)+"\n").getBytes(StandardCharsets.US_ASCII);
        if(bytes.length>MAX_BYTES)throw new IllegalStateException("Record too large");return bytes;
    }
    static MagicPracticeRecord decode(byte[] bytes) {
        if(bytes==null||bytes.length==0||bytes.length>MAX_BYTES) throw new IllegalArgumentException("Invalid record length");
        byte[] copy=bytes.clone();String[] lines=new String(copy,StandardCharsets.US_ASCII).split("\n",-1);
        if(lines.length!=8||!HEADER.equals(lines[0])||!MagicPracticeWire.FAMILY.equals(lines[1])||
            !Integer.toString(MagicPracticeWire.RECIPE).equals(lines[2])||!lines[6].matches("sha256:[0-9a-f]{64}")||!lines[7].isEmpty())
            throw new IllegalArgumentException("Invalid local record format");
        String[] tokens=lines[5].split(",",-1);Integer[] values=new Integer[tokens.length];
        for(int i=0;i<tokens.length;i++) {
            if("-".equals(tokens[i]))continue;
            if(!tokens[i].matches("[1-9]|[12][0-9]"))throw new IllegalArgumentException("Noncanonical cell value");
            values[i]=Integer.parseInt(tokens[i]);
        }
        MagicPracticeRecord r=new MagicPracticeRecord(lines[3],lines[4],values);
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
    @Override public boolean equals(Object o){return o instanceof MagicPracticeRecord&&Arrays.equals(encode(),((MagicPracticeRecord)o).encode());}
    @Override public int hashCode(){return Arrays.hashCode(encode());}
}
