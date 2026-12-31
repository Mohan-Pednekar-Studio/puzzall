package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Host-only witness over visible clues and classical binary rules; no solver goes in the app. */
public final class BinaryPracticeHostSmoke {
    private static final NumericPracticeFamily B=NumericPracticeFamily.BINARY;
    private static final NumericPracticeFamily[] OTHERS={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT,NumericPracticeFamily.LATIN};
    static boolean lineFits(int mask,int n){
        if(Integer.bitCount(mask)!=n/2)return false;
        for(int k=0;k<n-2;k++){int triple=(mask>>k)&7;if(triple==0||triple==7)return false;}
        return true;
    }
    static int possible(List<Integer> values,int pos){
        int bits=0;for(int v:values)bits|=1<<((v>>pos)&1);return bits;
    }
    static List<Integer> filter(List<Integer> values,int pos,int allowed){
        List<Integer> result=new ArrayList<>();for(int v:values)if((allowed&(1<<((v>>pos)&1)))!=0)result.add(v);return result;
    }
    static List<List<Integer>> solve(List<List<Integer>> domains,int n,int[] budget){
        if(--budget[0]<0)throw new AssertionError("Witness search exhausted");
        boolean changed;
        do{
            changed=false;
            for(int r=0;r<n;r++)for(int c=0;c<n;c++){
                List<Integer> row=domains.get(r),col=domains.get(n+c);
                int allowed=possible(row,c)&possible(col,r);if(allowed==0)return null;
                List<Integer> rr=filter(row,c,allowed),cc=filter(col,r,allowed);
                if(rr.size()!=row.size()){domains.set(r,rr);changed=true;}
                if(cc.size()!=col.size()){domains.set(n+c,cc);changed=true;}
            }
            for(int offset:new int[]{0,n}){
                HashSet<Integer> fixed=new HashSet<>();
                for(int i=offset;i<offset+n;i++){
                    List<Integer> line=domains.get(i);
                    if(line.isEmpty()||(line.size()==1&&!fixed.add(line.get(0))))return null;
                }
                for(int i=offset;i<offset+n;i++){
                    List<Integer> line=domains.get(i);if(line.size()==1)continue;
                    List<Integer> next=new ArrayList<>();for(int v:line)if(!fixed.contains(v))next.add(v);
                    if(next.isEmpty())return null;
                    if(next.size()!=line.size()){domains.set(i,next);changed=true;}
                }
            }
        }while(changed);
        int best=-1,min=Integer.MAX_VALUE;
        for(int i=0;i<domains.size();i++){int size=domains.get(i).size();if(size>1&&size<min){best=i;min=size;}}
        if(best<0)return domains;
        for(int v:domains.get(best)){
            List<List<Integer>> next=new ArrayList<>(domains);next.set(best,java.util.Collections.singletonList(v));
            List<List<Integer>> result=solve(next,n,budget);if(result!=null)return result;
        }
        return null;
    }
    static Integer[] fixture(Integer[] clues,int n){
        List<List<Integer>> domains=new ArrayList<>();
        for(int line=0;line<2*n;line++){
            List<Integer> domain=new ArrayList<>();
            for(int mask=0;mask<(1<<n);mask++)if(lineFits(mask,n)){
                boolean matches=true;
                for(int i=0;i<n;i++){Integer clue=clues[line<n?line*n+i:i*n+line-n];if(clue!=null&&clue!=((mask>>i)&1)){matches=false;break;}}
                if(matches)domain.add(mask);
            }
            domains.add(domain);
        }
        List<List<Integer>> result=solve(domains,n,new int[]{100000});
        check(result!=null,"No visible-rule witness");
        Integer[] solved=new Integer[n*n];
        for(int r=0;r<n;r++)for(int c=0;c<n;c++)solved[r*n+c]=(result.get(r).get(0)>>c)&1;
        return solved;
    }
    static int first(Integer[] values,Integer target){
        int i=Arrays.asList(values).indexOf(target);check(i>=0,"Missing witnessed cell");return i;
    }
    public static void main(String[] args)throws Exception {
        check(B.supports("beginner")&&B.supports("medium")&&!B.supports("easy")&&!B.supports("hard")&&!B.supports("expert"),"Actual two binary bands");
        Path root=Files.createTempDirectory("puzzall-binary-host-");
        try{
            NumericPracticeWire wire=new NumericPracticeWire(B);
            Backend[] otherStores=new Backend[OTHERS.length];byte[][] otherBytes=new byte[OTHERS.length][];
            for(int i=0;i<OTHERS.length;i++){
                otherStores[i]=new Backend(root,OTHERS[i]);
                NumericPracticeController c=controller(new NumericPracticeWire(OTHERS[i]),otherStores[i]);
                c.reload();c.startNew("beginner","42",false);otherBytes[i]=otherStores[i].read();
            }
            String[] bands={"beginner","beginner","medium","medium"},seeds={"1","3","1","314"};
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=seeds[k];int n=6+2*k;
                Backend backend=new Backend(root,B);
                if(Files.exists(backend.path))Files.delete(backend.path);
                NumericPracticeController c=controller(wire,backend);
                reject(()->c.startNew(band,seed,false),"Unobserved creation");
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing Binary path");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                Integer[] clues=initial.board.givens();int count=n*n;
                check(initial.board.family==B&&initial.board.size==n&&clues.length==count&&
                    Arrays.equals(initial.board.symbols(),new int[]{0,1})&&initial.board.target==null&&initial.board.regions()==null,"Actual geometry and palette");
                if(n==12)check(!seed.equals(initial.board.seed),"Accepted seed promotion not tested");
                int cell=first(clues,null),lockedZero=first(clues,0),lockedOne=first(clues,1);
                byte[] exact=backend.read();int writes=backend.writes;
                reject(()->c.edit(lockedZero,null),"Locked zero cleared");
                reject(()->c.edit(lockedZero,1),"Locked zero changed");
                reject(()->c.edit(lockedOne,0),"Locked one changed");
                reject(()->c.edit(cell,2),"Nonbinary symbol");
                reject(()->c.edit(cell,-1),"Negative symbol");
                reject(()->c.startNew(band,seed,false),"Replacement without confirmation");
                same(initial,c.edit(cell,null).session);check(backend.writes==writes,"Rejected/no-op inputs wrote bytes");
                NumericPracticeSession zero=c.edit(cell,0).session;
                check(zero.entries()[cell]!=null&&zero.entries()[cell]==0&&c.snapshot().filled()==firstFilled(clues)+1,"Zero treated as empty");
                byte[] zeroBytes=backend.read();check(!Arrays.equals(exact,zeroBytes),"Zero did not persist");
                check(NumericPracticeRecord.decode(B,zeroBytes).entries()[cell]==0,"Record decoded zero as blank");
                same(zero,controller(wire,backend).reload().session);
                same(initial,c.undo().session);check(Arrays.equals(exact,backend.read()),"Undo did not restore exact bytes");
                c.edit(cell,1);same(initial,c.edit(cell,null).session);
                c.edit(cell,0);reject(()->c.restart(false),"Restart without confirmation");
                same(initial,c.restart(true).session);check(Arrays.equals(exact,backend.read()),"Restart changed board identity");
                for(int i=0;i<OTHERS.length;i++){
                    final int index=i;
                    reject(()->NumericPracticeRecord.decode(B,otherBytes[index]),"Other record admitted");
                    reject(()->NumericPracticeRecord.decode(OTHERS[index],zeroBytes),"Binary record admitted to old family");
                    String[] tokens=new String(otherBytes[i],StandardCharsets.US_ASCII).split("\\n",-1)[5].split(",",-1);
                    tokens[0]="0";
                    byte[] forged=changeLine(otherBytes[i],5,String.join(",",tokens));
                    reject(()->NumericPracticeRecord.decode(OTHERS[index],forged),"Old record's zero admitted");
                    check(Arrays.equals(otherBytes[i],otherStores[i].read()),"Other record changed");
                }
                // The witness is constructed from visible clues only. Complete all but
                // one editable square with its valid value, then flip that last one.
                Integer[] solved=fixture(clues,n);
                for(int i=0;i<count;i++)if(clues[i]==null&&i!=cell)c.edit(i,solved[i]);
                NumericPracticeSession conflict=c.edit(cell,1-solved[cell]).session;
                check(!conflict.board.solved&&NumericPracticeWire.contains(conflict.board.conflicts(),cell),"Actual row/column count conflict missing");
                same(conflict,controller(wire,backend).reload().session);
                c.edit(cell,solved[cell]);
                check(c.snapshot().session.board.solved&&!c.snapshot().canEdit(cell)&&!c.snapshot().canUndo(),"Terminal solve not frozen");
                same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                if(k==0){
                    NumericPracticeController stale=controller(wire,backend);stale.reload();c.edit(cell,0);
                    reject(()->stale.edit(cell,1),"Stale writer accepted");
                    check(!stale.snapshot().canStart(),"Stale writable");same(zero,stale.reload().session);same(initial,c.restart(true).session);
                    backend.failAfter=true;reject(()->c.edit(cell,0),"Uncertain write adopted");backend.failAfter=false;
                    check(!c.snapshot().canStart(),"Uncertain writable");same(zero,c.reload().session);same(initial,c.restart(true).session);
                    byte[] damage={1,2,3};backend.put(damage);
                    check(c.reload().status==NumericPracticeController.Status.MALFORMED,"Damaged record not detected");
                    reject(()->c.startNew(band,seed,false),"Damaged bytes overwritten silently");
                    check(Arrays.equals(damage,backend.read()),"Damaged bytes changed");same(initial,c.startNew(band,seed,true).session);
                    NumericPracticeController unavailable=controller(new NumericPracticeWire(B,request->null),backend);
                    reject(unavailable::reload,"Unavailable engine admitted");
                    check(!unavailable.snapshot().canStart()&&Arrays.equals(exact,backend.read()),"Unavailable engine changed save");
                    NumericPracticeWire bogus=new NumericPracticeWire(B,request->("{\"solution\":[0],"+
                        new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8).substring(1)).getBytes(StandardCharsets.UTF_8));
                    reject(()->bogus.generate(band,seed),"Answer-bearing reply admitted");
                }
                reject(()->wire.evaluate(band,initial.board.seed,new Integer[81]),"Wrong cardinality");
                System.out.println("Binary Puzzle "+band+" "+n+"x"+n+" accepted="+initial.board.seed+
                    ": actual zero entry, clear/undo, locked zero, row/column conflict, terminal solve and durable isolation");
            }
            System.out.println("Binary Puzzle 4/4 actual geometries across both V2 bands passed. Host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.delete(p);}}
    }
    static int firstFilled(Integer[] entries){int n=0;for(Integer v:entries)if(v!=null)n++;return n;}
}
