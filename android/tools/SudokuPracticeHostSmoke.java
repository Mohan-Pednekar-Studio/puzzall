package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.Locale;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Real native V2 Sudoku replay, family-specific records and controller operations. */
public final class SudokuPracticeHostSmoke {
    private static final NumericPracticeFamily S=NumericPracticeFamily.SUDOKU,M=NumericPracticeFamily.MAGIC;
    static boolean sharesUnit(int a,int b,int[] map){return a/9==b/9||a%9==b%9||map[a]==map[b];}
    // Test-only independent mathematical witness based solely on visible givens.
    static boolean solve(Integer[] a,int[] map){
        int blank=-1;
        for(int i=0;i<a.length;i++)if(a[i]==null){blank=i;break;}
        if(blank<0)return true;
        for(int v=1;v<=9;v++){
            boolean legal=true;
            for(int j=0;j<a.length;j++)if(a[j]!=null&&a[j]==v&&sharesUnit(blank,j,map)){legal=false;break;}
            if(legal){a[blank]=v;if(solve(a,map))return true;a[blank]=null;}
        }
        return false;
    }
    public static void main(String[] args)throws Exception{
        check("Number Place".equals(S.displayName(Locale.JAPAN))&&"Sudoku".equals(S.displayName(Locale.US)),"Market naming");
        check(!M.supports("medium")&&S.supports("medium")&&!S.supports("hard"),"Band admission");
        Path root=Files.createTempDirectory("puzzall-sudoku-host-");
        try{
            NumericPracticeWire wire=new NumericPracticeWire(S),magicWire=new NumericPracticeWire(M);
            Backend magic=new Backend(root,M);
            NumericPracticeController mc=controller(magicWire,magic);mc.reload();mc.startNew("beginner","42",false);
            byte[] magicBefore=magic.read();
            for(String band:new String[]{"beginner","easy","medium"}){
                Backend backend=new Backend(root,S);
                if(Files.exists(backend.path))Files.delete(backend.path);
                NumericPracticeController c=controller(wire,backend);
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Family-specific absence");
                NumericPracticeSession initial=c.startNew(band,"42",false).session;
                Integer[] given=initial.board.givens();int[] regions=initial.board.regions();
                check(initial.board.family==S&&initial.board.size==9&&given.length==81&&regions.length==81&&
                    initial.board.target==null&&Arrays.equals(initial.board.symbols(),new int[]{1,2,3,4,5,6,7,8,9}),"Engine Sudoku shape");
                for(int i=0;i<81;i++)check(regions[i]==i/27*3+i%9/3,"Exact classic geometry");
                int blank=-1,clue=-1;
                outer:for(int i=0;i<81;i++)if(given[i]==null)for(int j=0;j<81;j++)if(given[j]!=null&&sharesUnit(i,j,regions)){blank=i;clue=j;break outer;}
                check(blank>=0&&clue>=0,"Actual conflict fixture");
                final int cell=blank,locked=clue;final int value=given[locked];
                byte[] original=backend.read();int writes=backend.writes;
                reject(()->c.edit(locked,null),"Locked given edit");
                reject(()->c.edit(cell,10),"Unknown digit");reject(()->c.startNew(band,"43",false),"Unconfirmed replacement");
                check(backend.writes==writes,"Rejected actions wrote storage");
                NumericPracticeSession conflict=c.edit(cell,value).session;
                check(NumericPracticeWire.contains(conflict.board.conflicts(),cell),"Actual conflict not returned");
                same(conflict,controller(wire,backend).reload().session);
                same(initial,c.undo().session);check(Arrays.equals(original,backend.read()),"Undo record bytes");
                c.edit(cell,value);same(initial,c.edit(cell,null).session);
                c.edit(cell,value);reject(()->c.restart(false),"Unconfirmed restart");
                same(initial,c.restart(true).session);
                check(Arrays.equals(original,backend.read()),"Restart must retain exact accepted root");
                reject(()->NumericPracticeRecord.decode(M,original),"Sudoku record admitted to Magic");
                reject(()->NumericPracticeRecord.decode(S,magicBefore),"Magic record admitted to Sudoku");
                NumericPracticeStore other=new NumericPracticeStore(magicWire,magic);
                NumericPracticeStore.Observation observation=other.load();reject(()->other.startNew(observation,initial),"Cross-family candidate adopted");
                NumericPracticeController stale=controller(wire,backend);stale.reload();c.edit(cell,value);
                reject(()->stale.edit(cell,1),"Stale writer accepted");check(!stale.snapshot().canStart(),"Stale result writable");
                same(conflict,stale.reload().session);same(initial,c.edit(cell,null).session);
                backend.failAfter=true;reject(()->c.edit(cell,value),"Uncertain write adopted");backend.failAfter=false;
                check(!c.snapshot().canStart(),"Uncertain write not fenced");same(conflict,c.reload().session);
                same(initial,c.restart(true).session);
                byte[] malformed=original.clone();malformed[malformed.length-2]^=1;backend.put(malformed);
                check(c.reload().status==NumericPracticeController.Status.MALFORMED,"Checksum corruption not recognized");
                reject(()->c.startNew(band,"42",false),"Malformed replaced silently");
                same(initial,c.startNew(band,"42",true).session);
                NumericPracticeController unavailable=controller(new NumericPracticeWire(S,request->null),backend);
                reject(unavailable::reload,"Unavailable engine admitted");
                check(!unavailable.snapshot().canStart()&&Arrays.equals(original,backend.read()),"Unavailable engine damaged record");
                NumericPracticeWire leaked=new NumericPracticeWire(S,request->("{\"solution\":[1],"+
                    new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8).substring(1)).getBytes(StandardCharsets.UTF_8));
                reject(()->leaked.generate(band,"42"),"Answer field accepted");
                NumericPracticeWire wrongMap=new NumericPracticeWire(S,request->new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8)
                    .replace("\"regions\":[0,", "\"regions\":[8,").getBytes(StandardCharsets.UTF_8));
                reject(()->wrongMap.generate(band,"42"),"Wrong region geometry accepted");
                reject(()->wire.evaluate(band,initial.board.seed,new Integer[9]),"Wrong input length admitted");
                check(Arrays.equals(magicBefore,magic.read()),"Sudoku operations changed Magic practice");
                if("beginner".equals(band)){
                    Integer[] witness=given.clone();check(solve(witness,regions),"No mathematical witness");
                    for(int i=0;i<81;i++)if(given[i]==null)c.edit(i,witness[i]);
                    check(c.snapshot().session.board.solved&&!c.snapshot().canEdit(cell)&&!c.snapshot().canUndo(),"Terminal solve not frozen");
                    same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                }
                NumericPracticeSession newer=c.startNew(band,"43",true).session;
                check(!newer.board.seed.equals(initial.board.seed),"New puzzle unchanged");
                System.out.println("Puzzall Sudoku "+band+": actual V2 JNI, region geometry, durable conflict/undo/recovery"+("beginner".equals(band)?", terminal solve":""));
            }
            check(Arrays.equals(magicBefore,magic.read()),"Final Magic practice changed");
            System.out.println("3/3 Sudoku bands and family isolation passed. Host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.delete(p);}}
    }
}
