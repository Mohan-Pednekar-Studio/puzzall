package com.mohanpednekar.puzzall;

import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.channels.FileChannel;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.security.MessageDigest;
import java.util.Arrays;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;

/** Real shared JNI input-only engine and actual host atomic files; not Android runtime proof. */
public final class MagicPracticeHostSmoke {
    interface Checked { void run() throws Exception; }
    static void check(boolean ok,String message){if(!ok)throw new AssertionError(message);}
    static void reject(Checked action,String message) throws Exception {
        try{action.run();}catch(IOException|IllegalArgumentException|IllegalStateException|org.json.JSONException expected){return;}
        throw new AssertionError(message);
    }
    static final class Backend implements NumericPracticeStore.Backend {
        final Path path;boolean failBefore,failAfter,noWrite,failRead;int writes;
        Backend(Path dir){this(dir,NumericPracticeFamily.MAGIC);}
        Backend(Path dir,NumericPracticeFamily family){path=dir.resolve(family.fileName);}
        @Override public byte[] read() throws IOException {
            if(failRead)throw new IOException("Injected read failure");
            return Files.exists(path)?Files.readAllBytes(path):null;
        }
        @Override public void write(byte[] data) throws IOException {
            writes++;if(noWrite)return;Path pending=path.resolveSibling(path.getFileName()+".pending");
            try{
                try(FileChannel file=FileChannel.open(pending,StandardOpenOption.CREATE_NEW,StandardOpenOption.WRITE)){
                    ByteBuffer b=ByteBuffer.wrap(data);while(b.hasRemaining())file.write(b);file.force(true);
                }
                if(failBefore)throw new IOException("Injected failure before atomic rename");
                Files.move(pending,path,StandardCopyOption.ATOMIC_MOVE,StandardCopyOption.REPLACE_EXISTING);
                if(failAfter)throw new IOException("Injected uncertainty after rename");
            }finally{Files.deleteIfExists(pending);}
        }
        void put(byte[] data)throws IOException{Files.write(path,data);}
    }
    static NumericPracticeController controller(NumericPracticeWire wire,Backend backend){
        return new NumericPracticeController(wire,new NumericPracticeStore(wire,backend));
    }
    static void same(NumericPracticeSession a,NumericPracticeSession b){
        check(a.sameInput(b)&&NumericPracticeRecord.from(a).equals(NumericPracticeRecord.from(b)),"Exact accepted replay mismatch");
    }
    static byte[] changeLine(byte[] bytes,int index,String value)throws Exception{
        String[] lines=new String(bytes,StandardCharsets.US_ASCII).split("\n",-1);lines[index]=value;
        String body=String.join("\n",Arrays.copyOf(lines,6))+"\n";
        StringBuilder checksum=new StringBuilder();for(byte b:MessageDigest.getInstance("SHA-256").digest(body.getBytes(StandardCharsets.US_ASCII)))
            checksum.append(String.format(java.util.Locale.ROOT,"%02x",b&255));
        return (body+"sha256:"+checksum+"\n").getBytes(StandardCharsets.US_ASCII);
    }
    static int[] fixture(Integer[] givens){
        // Mathematical 3x3 test-only witness using visible clues; never imported into the Android app.
        int[] base={8,1,6,3,5,7,4,9,2};
        for(int transform=0;transform<8;transform++){
            int[] values=new int[9];
            for(int r=0;r<3;r++)for(int c=0;c<3;c++){
                int y=r,x=c;if((transform&4)!=0)x=2-x;
                for(int k=0;k<(transform&3);k++){int t=y;y=x;x=2-t;}
                values[r*3+c]=base[y*3+x];
            }
            boolean matches=true;for(int i=0;i<9;i++)if(givens[i]!=null&&givens[i]!=values[i])matches=false;
            if(matches)return values;
        }throw new AssertionError("No compatible fixture");
    }
    public static void main(String[] args)throws Exception{
        Path root=Files.createTempDirectory("puzzall-magic-host-");
        try{
            NumericPracticeWire wire=new NumericPracticeWire(NumericPracticeFamily.MAGIC);
            for(String band:new String[]{"beginner","easy"}){
                Backend backend=new Backend(Files.createDirectory(root.resolve(band)));
                NumericPracticeController c=controller(wire,backend);
                check(!c.snapshot().canStart(),"Write gate initially open");
                reject(()->c.startNew(band,"12345",false),"Unobserved creation");
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Absence not confirmed");
                NumericPracticeSession initial=c.startNew(band,"12345",false).session;
                int size=initial.board.size,count=size*size;
                check(initial.board.band.equals(band)&&initial.board.target==size*(count+1)/2&&!initial.board.solved,"Wrong actual initial board");
                if("easy".equals(band))check(size>3,"No larger actual Easy fixture");
                int blank=-1,clue=-1;Integer[] givens=initial.board.givens();
                for(int i=0;i<count;i++)if(givens[i]==null)blank=i;else clue=i;
                check(blank>=0&&clue>=0,"Missing actual input or clue");final int cell=blank,locked=clue;
                int writes=backend.writes;
                reject(()->c.edit(locked,null),"Locked clue changed");
                reject(()->c.edit(cell,count+1),"Unknown symbol accepted");
                reject(()->c.startNew(band,"12346",false),"Replacement without confirmation");
                same(initial,c.edit(cell,null).session);check(backend.writes==writes,"Rejected/no-op action wrote bytes");
                NumericPracticeSession changed=c.edit(cell,givens[locked]).session;
                check(changed.board.conflicts().length>0&&changed.entries()[cell].equals(givens[locked]),"Engine duplicate conflict not visible");
                same(changed,controller(wire,backend).reload().session);
                same(initial,c.undo().session);check(!c.snapshot().canUndo(),"Unexpected undo history");
                c.edit(cell,givens[locked]);reject(()->c.restart(false),"Unconfirmed restart");
                same(initial,c.restart(true).session);check(!c.snapshot().canUndo(),"Restart retained undo history");
                byte[] clean=backend.read();NumericPracticeRecord record=NumericPracticeRecord.decode(NumericPracticeFamily.MAGIC,clean);
                same(initial,record.restore(wire));check(record.seed.equals(initial.board.seed),"Record did not preserve accepted seed");
                Integer[] copy=record.entries();copy[locked]=null;check(record.entries()[locked]!=null,"Record leaked mutable entries");
                reject(()->NumericPracticeRecord.decode(NumericPracticeFamily.MAGIC,changeLine(clean,0,"EXTRA-PRACTICE/2")),"Other app record namespace admitted");
                reject(()->NumericPracticeRecord.decode(NumericPracticeFamily.MAGIC,changeLine(clean,2,"1")),"Wrong recipe admitted");
                reject(()->NumericPracticeRecord.decode(NumericPracticeFamily.MAGIC,changeLine(clean,4,"01")),"Noncanonical seed admitted");
                byte[] corrupt=clean.clone();corrupt[corrupt.length-2]^=1;
                reject(()->NumericPracticeRecord.decode(NumericPracticeFamily.MAGIC,corrupt),"Checksum corruption admitted");
                String[] tokens=new String(clean,StandardCharsets.US_ASCII).split("\n",-1)[5].split(",");
                tokens[locked]="-";byte[] changedClue=changeLine(clean,5,String.join(",",tokens));
                backend.put(changedClue);reject(c::reload,"Checksummed changed clue replayed");
                check(!c.snapshot().canStart()&&Arrays.equals(changedClue,backend.read()),"Engine refusal considered replaceable");
                backend.put(clean);same(initial,c.reload().session);
                NumericPracticeController stale=controller(wire,backend);same(initial,stale.reload().session);
                c.edit(cell,givens[locked]);reject(()->stale.edit(cell,1),"Stale writer accepted");
                check(!stale.snapshot().canStart()&&stale.snapshot().session==null,"Stale writer not fenced");
                same(changed,stale.reload().session);same(initial,c.edit(cell,null).session);
                backend.failBefore=true;reject(()->c.edit(cell,givens[locked]),"Failure before rename adopted");backend.failBefore=false;
                check(!c.snapshot().canStart(),"Failed commit retained writable snapshot");same(initial,c.reload().session);
                backend.noWrite=true;reject(()->c.edit(cell,givens[locked]),"Silent no-write adopted");backend.noWrite=false;
                same(initial,c.reload().session);
                backend.failAfter=true;reject(()->c.edit(cell,givens[locked]),"Uncertain post-rename adopted");backend.failAfter=false;
                check(!c.snapshot().canStart(),"Uncertain commit not fenced");
                reject(()->c.startNew(band,"12346",true),"Uncertain record replaced");
                same(changed,c.reload().session);same(initial,c.edit(cell,null).session);
                if(size==3){
                    int[] answer=fixture(givens);
                    for(int i=0;i<count;i++)if(givens[i]==null)c.edit(i,answer[i]);
                    check(c.snapshot().session.board.solved&&!c.snapshot().canEdit(cell)&&!c.snapshot().canUndo(),"Actual terminal board not frozen");
                    same(c.snapshot().session,controller(wire,backend).reload().session);
                    same(initial,c.restart(true).session);
                }
                NumericPracticeSession next=c.startNew(band,"12346",true).session;
                check(!next.board.seed.equals(initial.board.seed),"Explicit new puzzle did not change accepted seed");
                byte[] valid=backend.read(),oversized=new byte[NumericPracticeFamily.MAGIC.maxBytes+1];
                backend.put(oversized);reject(c::reload,"Oversize treated as absent/malformed");
                check(!c.snapshot().canStart()&&Arrays.equals(oversized,backend.read()),"Oversize replaceable");
                backend.put(valid);backend.failRead=true;reject(c::reload,"Unavailable storage adopted");backend.failRead=false;
                check(!c.snapshot().canStart(),"Unreadable state enabled write");
                backend.put(new byte[]{1,2,3});check(c.reload().status==NumericPracticeController.Status.MALFORMED,"Malformed recovery missing");
                reject(()->c.startNew(band,"12345",false),"Malformed silently replaced");check(Arrays.equals(new byte[]{1,2,3},backend.read()),"Malformed bytes changed");
                same(initial,c.startNew(band,"12345",true).session);
                NumericPracticeController unavailable=controller(new NumericPracticeWire(NumericPracticeFamily.MAGIC,request->null),backend);
                byte[] intact=backend.read();reject(unavailable::reload,"Unavailable engine adopted");
                check(!unavailable.snapshot().canStart()&&Arrays.equals(intact,backend.read()),"Unavailable engine overwrote practice");
                NumericPracticeWire wrongSchema=new NumericPracticeWire(NumericPracticeFamily.MAGIC,request->new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8)
                    .replace("\"schemaVersion\":2","\"schemaVersion\":\"2\"").getBytes(StandardCharsets.UTF_8));
                reject(()->wrongSchema.generate(band,"12345"),"Coerced schema admitted");
                NumericPracticeWire leaked=new NumericPracticeWire(NumericPracticeFamily.MAGIC,request->("{\"solution\":[1],"+
                    new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8).substring(1)).getBytes(StandardCharsets.UTF_8));
                reject(()->leaked.generate(band,"12345"),"Answer-bearing response admitted");
                NumericPracticeWire duplicate=new NumericPracticeWire(NumericPracticeFamily.MAGIC,request->new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8)
                    .replace("\"schemaVersion\":2","\"schemaVersion\":2,\"schemaVersion\":2").getBytes(StandardCharsets.UTF_8));
                reject(()->duplicate.generate(band,"12345"),"Duplicate JSON key admitted");
                System.out.println("Puzzall Magic Square "+band+" "+size+"x"+size+": actual JNI, committed conflict/edit/undo/restart, exact recovery/CAS passed"+(size==3?", terminal board":""));
            }
            System.out.println("Puzzall local Magic Square 2/2 real V2 bands passed. Host mechanics/storage only, no Android runtime proof.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.delete(p);}}
    }
}
