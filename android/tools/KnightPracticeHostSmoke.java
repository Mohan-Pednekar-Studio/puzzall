package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Real input-only JNI Knight's Tour and isolated durable input, not Android runtime proof. */
public final class KnightPracticeHostSmoke {
    private static final NumericPracticeFamily K=NumericPracticeFamily.KNIGHT,M=NumericPracticeFamily.MAGIC,S=NumericPracticeFamily.SUDOKU;
    static boolean move(int a,int b,int size) {
        int dr=Math.abs(a/size-b/size),dc=Math.abs(a%size-b%size);
        return dr==1&&dc==2||dr==2&&dc==1;
    }
    // Test-only mathematical witness, using the visible givens and knight adjacency.
    // Reserved clue cells are visited only at their printed number.
    static boolean tour(Integer[] values,Integer[] given,int size,int next,int previous) {
        if(next>values.length)return true;
        for(int i=0;i<values.length;i++){
            if(given[i]!=null&&given[i]!=next)continue;
            if(values[i]!=null)continue;
            if(previous>=0&&!move(previous,i,size))continue;
            boolean reserved=false;
            for(int j=0;j<given.length;j++)if(i!=j&&given[j]!=null&&given[j]==next){reserved=true;break;}
            if(reserved)continue;
            values[i]=next;
            if(tour(values,given,size,next+1,i))return true;
            values[i]=null;
        }
        return false;
    }
    public static void main(String[] args)throws Exception {
        check(K.supports("hard")&&!K.supports("expert")&&!S.supports("hard")&&!M.supports("medium"),"Band admission");
        Path root=Files.createTempDirectory("puzzall-knight-host-");
        try {
            NumericPracticeWire wire=new NumericPracticeWire(K);
            Backend magic=new Backend(root,M),sudoku=new Backend(root,S);
            NumericPracticeController mc=controller(new NumericPracticeWire(M),magic);
            NumericPracticeController sc=controller(new NumericPracticeWire(S),sudoku);
            mc.reload();mc.startNew("beginner","42",false);sc.reload();sc.startNew("beginner","42",false);
            byte[] magicBytes=magic.read(),sudokuBytes=sudoku.read();
            int geometry=0,highNumber=0;
            for(String band:new String[]{"beginner","easy","medium","hard"}){
                Backend backend=new Backend(root,K);
                if(Files.exists(backend.path))Files.delete(backend.path);
                NumericPracticeController c=controller(wire,backend);
                reject(()->c.startNew(band,"42",false),"Unobserved creation");
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing Knight path");
                NumericPracticeSession initial=c.startNew(band,"42",false).session;
                int size=initial.board.size,count=size*size;
                Integer[] givens=initial.board.givens();int[] symbols=initial.board.symbols();
                check(initial.board.family==K&&(size==5||size==6)&&initial.board.target==null&&initial.board.regions()==null&&
                    givens.length==count&&symbols.length==count,"Exact Knight geometry");
                for(int i=0;i<count;i++)check(symbols[i]==i+1,"Wrong actual palette");
                if("hard".equals(band))check(!"42".equals(initial.board.seed),"Accepted seed failed to advance");
                int blank=-1,clue=-1;for(int i=0;i<count;i++)if(givens[i]==null)blank=i;else clue=i;
                check(blank>=0&&clue>=0,"Missing actual editable and locked squares");
                final int cell=blank,locked=clue;
                byte[] exact=backend.read();int writes=backend.writes;
                reject(()->c.edit(locked,null),"Locked clue changed");
                reject(()->c.edit(cell,count+1),"Unknown symbol");
                reject(()->c.startNew(band,"42",false),"Replacement without confirmation");
                same(initial,c.edit(cell,null).session);check(backend.writes==writes,"Rejected/no-op inputs wrote bytes");
                NumericPracticeSession duplicate=c.edit(cell,givens[locked]).session;
                check(NumericPracticeWire.contains(duplicate.board.conflicts(),cell),"Actual duplicate conflict missing");
                same(duplicate,controller(wire,backend).reload().session);
                same(initial,c.undo().session);check(Arrays.equals(exact,backend.read()),"Undo changed accepted record bytes");
                boolean testedGeometry=false;
                for(int i=0;i<count&&!testedGeometry;i++)if(givens[i]==null)
                    for(int j=0;j<count&&!testedGeometry;j++)if(givens[j]!=null&&!move(i,j,size))
                        for(int value:symbols)if(!Arrays.asList(givens).contains(value)&&Math.abs(value-givens[j])==1){
                            NumericPracticeSession conflict=c.edit(i,value).session;
                            check(NumericPracticeWire.contains(conflict.board.conflicts(),i),"Actual illegal consecutive move not flagged");
                            same(initial,c.undo().session);geometry++;testedGeometry=true;break;
                        }
                if(count==36){
                    NumericPracticeSession high=c.edit(cell,36).session;
                    check(high.entries()[cell]==36,"High symbol missing");
                    same(high,controller(wire,backend).reload().session);
                    same(initial,c.undo().session);highNumber++;
                }
                c.edit(cell,givens[locked]);same(initial,c.edit(cell,null).session);
                c.edit(cell,givens[locked]);reject(()->c.restart(false),"Restart without confirmation");
                same(initial,c.restart(true).session);
                check(Arrays.equals(exact,backend.read()),"Restart changed accepted identity");
                reject(()->NumericPracticeRecord.decode(K,magicBytes),"Magic record admitted");
                reject(()->NumericPracticeRecord.decode(K,sudokuBytes),"Sudoku record admitted");
                reject(()->NumericPracticeRecord.decode(M,exact),"Knight record admitted to Magic");
                reject(()->NumericPracticeRecord.decode(S,exact),"Knight record admitted to Sudoku");
                check(Arrays.equals(magicBytes,magic.read())&&Arrays.equals(sudokuBytes,sudoku.read()),"Other family record changed");
                if("beginner".equals(band)){
                    NumericPracticeController stale=controller(wire,backend);stale.reload();c.edit(cell,givens[locked]);
                    reject(()->stale.edit(cell,1),"Stale writer accepted");
                    check(!stale.snapshot().canStart(),"Stale state writable");same(duplicate,stale.reload().session);
                    same(initial,c.restart(true).session);
                    backend.failAfter=true;reject(()->c.edit(cell,givens[locked]),"Uncertain commit adopted");backend.failAfter=false;
                    check(!c.snapshot().canStart(),"Uncertain state writable");same(duplicate,c.reload().session);
                    same(initial,c.restart(true).session);
                    byte[] damage={1,2,3};backend.put(damage);
                    check(c.reload().status==NumericPracticeController.Status.MALFORMED,"Malformed save not detected");
                    reject(()->c.startNew(band,"42",false),"Damaged bytes overwritten silently");
                    check(Arrays.equals(damage,backend.read()),"Damaged bytes changed");
                    same(initial,c.startNew(band,"42",true).session);
                    NumericPracticeController unavailable=controller(new NumericPracticeWire(K,request->null),backend);
                    reject(unavailable::reload,"Unavailable engine admitted");
                    check(!unavailable.snapshot().canStart()&&Arrays.equals(exact,backend.read()),"Unavailable engine changed save");
                    NumericPracticeWire bogus=new NumericPracticeWire(K,request->("{\"solution\":[1],"+
                        new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8).substring(1)).getBytes(StandardCharsets.UTF_8));
                    reject(()->bogus.generate(band,"42"),"Answer-bearing reply admitted");
                    Integer[] witness=new Integer[count];check(tour(witness,givens,size,1,-1),"No mathematical witness");
                    for(int i=0;i<count;i++)if(givens[i]==null)c.edit(i,witness[i]);
                    check(c.snapshot().session.board.solved&&!c.snapshot().canEdit(cell)&&!c.snapshot().canUndo(),"Terminal solve not frozen");
                    same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                    NumericPracticeSession fresh=c.startNew(band,"43",true).session;
                    check(!fresh.board.seed.equals(initial.board.seed),"Explicit new puzzle unchanged");
                }
                reject(()->wire.evaluate(band,initial.board.seed,new Integer[9]),"Wrong cardinality accepted");
                System.out.println("Knight's Tour "+band+" "+size+"x"+size+" accepted="+initial.board.seed+
                    ": actual edit, replay, undo, restart and isolation"+("beginner".equals(band)?", terminal solve and recovery":""));
            }
            check(geometry>0&&highNumber>0,"No actual knight-move conflict or 6x6 high symbol tested");
            check(Arrays.equals(magicBytes,magic.read())&&Arrays.equals(sudokuBytes,sudoku.read()),"Final other-family bytes changed");
            System.out.println("Knight's Tour 4/4 real V2 bands passed. Host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.delete(p);}}
    }
}
