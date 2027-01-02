package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Real input-only JNI Latin Square and isolated durable input. Host only. */
public final class LatinPracticeHostSmoke {
    private static final NumericPracticeFamily L=NumericPracticeFamily.LATIN;
    private static final NumericPracticeFamily[] OTHERS={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT};

    // Test-only independent witness over visible clues and the public row/column rules.
    static boolean fits(Integer[] values,int n,int cell,int value){
        int row=cell/n,col=cell%n;
        for(int i=0;i<n;i++){
            if(Integer.valueOf(value).equals(values[row*n+i]))return false;
            if(Integer.valueOf(value).equals(values[i*n+col]))return false;
        }
        return true;
    }
    static boolean solve(Integer[] values,int n){
        int best=-1,count=n+1;
        for(int cell=0;cell<values.length;cell++)if(values[cell]==null){
            int choices=0;for(int v=1;v<=n;v++)if(fits(values,n,cell,v))choices++;
            if(choices==0)return false;
            if(choices<count){count=choices;best=cell;if(count==1)break;}
        }
        if(best<0)return true;
        for(int v=1;v<=n;v++)if(fits(values,n,best,v)){
            values[best]=v;if(solve(values,n))return true;values[best]=null;
        }
        return false;
    }
    static int[] witness(Integer[] clues,int n,boolean row){
        for(int i=0;i<clues.length;i++)if(clues[i]==null)
            for(int j=0;j<clues.length;j++)if(clues[j]!=null&&(row?i/n==j/n:i%n==j%n))return new int[]{i,j};
        throw new AssertionError("No actual blank/clue group");
    }

    public static void main(String[] args)throws Exception {
        check(L.supports("beginner")&&L.supports("easy")&&!L.supports("medium")&&!L.supports("hard")&&!L.supports("expert"),"Exact two bands");
        Path root=Files.createTempDirectory("puzzall-latin-host-");
        try {
            NumericPracticeWire wire=new NumericPracticeWire(L);
            Backend[] otherStores=new Backend[OTHERS.length];byte[][] otherBytes=new byte[OTHERS.length][];
            for(int i=0;i<OTHERS.length;i++){
                otherStores[i]=new Backend(root,OTHERS[i]);
                NumericPracticeController c=controller(new NumericPracticeWire(OTHERS[i]),otherStores[i]);
                c.reload();c.startNew("beginner","42",false);otherBytes[i]=otherStores[i].read();
            }
            String[] bands={"beginner","beginner","beginner","easy"};
            String[] seeds={"1","9","42","42"};
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=seeds[k];int expected=k+5;
                Backend backend=new Backend(root,L);
                if(Files.exists(backend.path))Files.delete(backend.path);
                NumericPracticeController c=controller(wire,backend);
                reject(()->c.startNew(band,seed,false),"Unobserved creation");
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing Latin path");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                int n=initial.board.size,count=n*n;
                Integer[] clues=initial.board.givens();int[] symbols=initial.board.symbols();
                check(initial.board.family==L&&n==expected&&clues.length==count&&symbols.length==n&&
                      initial.board.target==null&&initial.board.regions()==null,"Actual calibrated geometry");
                for(int i=0;i<n;i++)check(symbols[i]==i+1,"Wrong palette");
                if(expected==8)check(!seed.equals(initial.board.seed),"Accepted seed promotion was not exercised");
                int[] row=witness(clues,n,true),col=witness(clues,n,false);
                int cell=row[0],locked=row[1];
                byte[] exact=backend.read();int writes=backend.writes;
                reject(()->c.edit(locked,null),"Locked clue changed");
                reject(()->c.edit(cell,n+1),"Unknown symbol");
                reject(()->c.startNew(band,seed,false),"Replacement without confirmation");
                same(initial,c.edit(cell,null).session);check(backend.writes==writes,"Rejected/no-op inputs wrote bytes");
                NumericPracticeSession duplicate=c.edit(cell,clues[locked]).session;
                check(NumericPracticeWire.contains(duplicate.board.conflicts(),cell)&&NumericPracticeWire.contains(duplicate.board.conflicts(),locked),"Actual row conflict missing");
                same(duplicate,controller(wire,backend).reload().session);
                same(initial,c.undo().session);check(Arrays.equals(exact,backend.read()),"Undo changed record bytes");
                NumericPracticeSession column=c.edit(col[0],clues[col[1]]).session;
                check(NumericPracticeWire.contains(column.board.conflicts(),col[0])&&NumericPracticeWire.contains(column.board.conflicts(),col[1]),"Actual column conflict missing");
                same(initial,c.undo().session);
                NumericPracticeSession high=c.edit(cell,n).session;check(high.entries()[cell]==n,"Highest symbol missing");
                same(high,controller(wire,backend).reload().session);same(initial,c.undo().session);
                c.edit(cell,clues[locked]);same(initial,c.edit(cell,null).session);
                c.edit(cell,clues[locked]);reject(()->c.restart(false),"Restart without confirmation");
                same(initial,c.restart(true).session);check(Arrays.equals(exact,backend.read()),"Restart changed accepted identity");
                for(int i=0;i<OTHERS.length;i++){
                    final int index=i;
                    reject(()->NumericPracticeRecord.decode(L,otherBytes[index]),"Foreign family record admitted");
                    reject(()->NumericPracticeRecord.decode(OTHERS[index],exact),"Latin record admitted to another family");
                    check(Arrays.equals(otherBytes[i],otherStores[i].read()),"Other family record changed");
                }
                Integer[] solved=clues.clone();check(solve(solved,n),"No mathematical witness");
                for(int i=0;i<count;i++)if(clues[i]==null)c.edit(i,solved[i]);
                check(c.snapshot().session.board.solved&&!c.snapshot().canEdit(cell)&&!c.snapshot().canUndo(),"Terminal solve not frozen");
                same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                if(k==0){
                    NumericPracticeController stale=controller(wire,backend);stale.reload();c.edit(cell,clues[locked]);
                    reject(()->stale.edit(cell,1),"Stale writer accepted");
                    check(!stale.snapshot().canStart(),"Stale state writable");same(duplicate,stale.reload().session);
                    same(initial,c.restart(true).session);
                    backend.failAfter=true;reject(()->c.edit(cell,clues[locked]),"Uncertain commit adopted");backend.failAfter=false;
                    check(!c.snapshot().canStart(),"Uncertain state writable");same(duplicate,c.reload().session);same(initial,c.restart(true).session);
                    byte[] damage={1,2,3};backend.put(damage);
                    check(c.reload().status==NumericPracticeController.Status.MALFORMED,"Malformed save not detected");
                    reject(()->c.startNew(band,seed,false),"Damaged bytes overwritten silently");
                    check(Arrays.equals(damage,backend.read()),"Damaged bytes changed");same(initial,c.startNew(band,seed,true).session);
                    NumericPracticeController unavailable=controller(new NumericPracticeWire(L,request->null),backend);
                    reject(unavailable::reload,"Unavailable engine admitted");
                    check(!unavailable.snapshot().canStart()&&Arrays.equals(exact,backend.read()),"Unavailable engine changed save");
                    NumericPracticeWire bogus=new NumericPracticeWire(L,request->("{\"solution\":[1],"+
                        new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8).substring(1)).getBytes(StandardCharsets.UTF_8));
                    reject(()->bogus.generate(band,seed),"Answer-bearing reply admitted");
                    NumericPracticeSession fresh=c.startNew(band,"43",true).session;
                    check(!fresh.board.seed.equals(initial.board.seed),"Explicit new puzzle unchanged");
                }
                reject(()->wire.evaluate(band,initial.board.seed,new Integer[81]),"Wrong cardinality accepted");
                System.out.println("Latin Square "+band+" "+n+"x"+n+" accepted="+initial.board.seed+
                    ": actual row/column conflicts, edit, terminal solve, replay, undo, restart and isolation");
            }
            for(int i=0;i<OTHERS.length;i++)check(Arrays.equals(otherBytes[i],otherStores[i].read()),"Final other-family bytes changed");
            System.out.println("Latin Square 4/4 actual geometries across both V2 bands passed. Host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.delete(p);}}
    }
}
