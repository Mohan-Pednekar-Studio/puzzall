package com.mohanpednekar.puzzall;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.HashSet;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Host-only mathematical witness from visible clues and signs. No solver in the app. */
public final class FutoshikiPracticeHostSmoke {
    private static final NumericPracticeFamily F=NumericPracticeFamily.FUTOSHIKI;
    private static final NumericPracticeFamily[] OTHERS={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT,NumericPracticeFamily.LATIN,NumericPracticeFamily.BINARY};

    static boolean fits(Integer[] values,int n,NumericPracticeWire.Inequality[] signs,int cell,int value){
        for(int i=0;i<n;i++){
            if(Integer.valueOf(value).equals(values[cell/n*n+i]))return false;
            if(Integer.valueOf(value).equals(values[i*n+cell%n]))return false;
        }
        for(NumericPracticeWire.Inequality q:signs){
            if(q.less==cell&&(value>=n||(values[q.greater]!=null&&value>=values[q.greater])))return false;
            if(q.greater==cell&&(value<=1||(values[q.less]!=null&&value<=values[q.less])))return false;
        }
        return true;
    }
    static boolean solve(Integer[] values,int n,NumericPracticeWire.Inequality[] signs,int[] budget){
        if(--budget[0]<0)throw new AssertionError("Visible-rule witness search exhausted");
        int best=-1,count=n+1;
        for(int cell=0;cell<values.length;cell++)if(values[cell]==null){
            int choices=0;for(int v=1;v<=n;v++)if(fits(values,n,signs,cell,v))choices++;
            if(choices==0)return false;
            if(choices<count){count=choices;best=cell;if(count==1)break;}
        }
        if(best<0)return true;
        for(int v=1;v<=n;v++)if(fits(values,n,signs,best,v)){
            values[best]=v;if(solve(values,n,signs,budget))return true;values[best]=null;
        }
        return false;
    }
    static void malformed(String band,String seed,String raw,NumericPracticeWire.Inequality first,int count)throws Exception{
        String object="{\"greater\":"+first.greater+",\"less\":"+first.less+"}";
        int at=raw.indexOf("\"inequalities\":[")+ "\"inequalities\":[".length();
        int end=raw.indexOf(']',at);
        check(at>=0&&end>at&&raw.substring(at,end).startsWith(object),"Actual sign array");
        String[] replacements={
            "[]",
            "[{\"greater\":"+count+",\"less\":"+first.less+"}]",
            "[{\"greater\":"+first.less+",\"less\":"+first.less+"}]",
            "["+object+","+object+"]",
            "["+object+",{\"greater\":"+first.less+",\"less\":"+first.greater+"}]",
            "[{\"greater\":"+first.greater+",\"less\":"+first.less+",\"solution\":1}]"
        };
        for(String replacement:replacements){
            String forged=raw.substring(0,at-1)+replacement+raw.substring(end+1);
            NumericPracticeWire fake=new NumericPracticeWire(F,request->forged.getBytes(StandardCharsets.UTF_8));
            reject(()->fake.generate(band,seed),"Malformed directed clue admitted");
        }
    }
    public static void main(String[] args)throws Exception{
        check(F.supports("beginner")&&F.supports("easy")&&!F.supports("medium")&&!F.supports("hard")&&!F.supports("expert"),"Exact bands");
        Path root=Files.createTempDirectory("puzzall-futoshiki-host-");
        try{
            NumericPracticeWire wire=new NumericPracticeWire(F);
            Backend[] otherStores=new Backend[OTHERS.length];byte[][] otherBytes=new byte[OTHERS.length][];
            for(int i=0;i<OTHERS.length;i++){
                otherStores[i]=new Backend(root,OTHERS[i]);
                NumericPracticeController c=controller(new NumericPracticeWire(OTHERS[i]),otherStores[i]);
                c.reload();c.startNew("beginner","42",false);otherBytes[i]=otherStores[i].read();
            }
            String[] bands={"beginner","beginner","easy","easy","easy"},seeds={"1","3","1","9","51"};
            int[] sizes={4,5,5,6,7};
            HashSet<String> seenGlyphs=new HashSet<>();
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=seeds[k];int n=sizes[k],count=n*n;
                Backend backend=new Backend(root,F);
                if(Files.exists(backend.path))Files.delete(backend.path);
                NumericPracticeController c=controller(wire,backend);
                reject(()->c.startNew(band,seed,false),"Unobserved creation");
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing Futoshiki path");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                Integer[] clues=initial.board.givens();
                NumericPracticeWire.Inequality[] signs=initial.board.inequalities();
                check(initial.board.family==F&&initial.board.size==n&&clues.length==count&&
                    initial.board.symbols().length==n&&initial.board.target==null&&initial.board.regions()==null&&signs.length>0,"Actual geometry and signs");
                if(k==2)check(!seed.equals(initial.board.seed),"Accepted seed promotion not exercised");
                for(int i=0;i<n;i++)check(initial.board.symbols()[i]==i+1,"Wrong palette");
                for(NumericPracticeWire.Inequality q:signs){
                    boolean horizontal=q.less/n==q.greater/n,lesserFirst=q.less<q.greater;
                    String glyph=horizontal?(lesserFirst?"<":">"):(lesserFirst?"∧":"∨");
                    check(q.horizontal(n)==horizontal&&q.first()==Math.min(q.less,q.greater)&&q.glyph(n).equals(glyph),"Wrong clue orientation");
                    check(initial.board.inequalityRelations(q.less).contains("less than row "+(q.greater/n+1)+", column "+(q.greater%n+1))&&
                          initial.board.inequalityRelations(q.greater).contains("greater than row "+(q.less/n+1)+", column "+(q.less%n+1)),"Wrong spoken clue");
                    seenGlyphs.add(glyph);
                }
                int cell=Arrays.asList(clues).indexOf(null);check(cell>=0,"No editable square");
                byte[] exact=backend.read();int writes=backend.writes;
                for(int i=0;i<count;i++)if(clues[i]!=null){final int locked=i;reject(()->c.edit(locked,null),"Changed clue");break;}
                reject(()->c.edit(cell,0),"Zero admitted");reject(()->c.edit(cell,n+1),"Unknown symbol");
                reject(()->c.startNew(band,seed,false),"Replacement without confirmation");
                same(initial,c.edit(cell,null).session);check(backend.writes==writes,"Rejected/no-op input wrote bytes");
                NumericPracticeSession high=c.edit(cell,n).session;check(high.entries()[cell]==n,"Highest symbol missing");
                same(high,controller(wire,backend).reload().session);same(initial,c.undo().session);
                check(Arrays.equals(exact,backend.read()),"Undo did not restore exact bytes");
                NumericPracticeWire.Inequality witness=Arrays.stream(signs).filter(q->clues[q.less]==null||clues[q.greater]==null).findFirst().orElseThrow();
                if(clues[witness.less]==null)c.edit(witness.less,n);
                if(clues[witness.greater]==null)c.edit(witness.greater,1);
                NumericPracticeSession conflict=c.snapshot().session;
                check(NumericPracticeWire.contains(conflict.board.conflicts(),witness.less)&&
                      NumericPracticeWire.contains(conflict.board.conflicts(),witness.greater),"Actual inequality conflict missing");
                same(conflict,controller(wire,backend).reload().session);
                reject(()->c.restart(false),"Restart without confirmation");same(initial,c.restart(true).session);
                check(Arrays.equals(exact,backend.read()),"Restart changed accepted board");
                Integer[] solved=clues.clone();check(solve(solved,n,signs,new int[]{1000000}),"No visible-rule witness");
                for(int i=0;i<count;i++)if(clues[i]==null)c.edit(i,solved[i]);
                check(c.snapshot().session.board.solved&&!c.snapshot().canEdit(cell)&&!c.snapshot().canUndo(),"Terminal solve not frozen");
                same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                for(int i=0;i<OTHERS.length;i++){
                    final int index=i;
                    reject(()->NumericPracticeRecord.decode(F,otherBytes[index]),"Foreign family record admitted");
                    reject(()->NumericPracticeRecord.decode(OTHERS[index],exact),"Futoshiki record admitted to another family");
                    check(Arrays.equals(otherBytes[i],otherStores[i].read()),"Other family bytes changed");
                }
                if(k==0){
                    NumericPracticeController stale=controller(wire,backend);stale.reload();c.edit(cell,n);
                    reject(()->stale.edit(cell,1),"Stale writer accepted");
                    check(!stale.snapshot().canStart(),"Stale state writable");same(high,stale.reload().session);same(initial,c.restart(true).session);
                    backend.failAfter=true;reject(()->c.edit(cell,n),"Uncertain write adopted");backend.failAfter=false;
                    check(!c.snapshot().canStart(),"Uncertain state writable");same(high,c.reload().session);same(initial,c.restart(true).session);
                    byte[] damaged={1,2,3};backend.put(damaged);check(c.reload().status==NumericPracticeController.Status.MALFORMED,"Damaged record not detected");
                    reject(()->c.startNew(band,seed,false),"Damaged bytes overwritten silently");
                    check(Arrays.equals(damaged,backend.read()),"Damaged bytes changed");same(initial,c.startNew(band,seed,true).session);
                    NumericPracticeController unavailable=controller(new NumericPracticeWire(F,request->null),backend);
                    reject(unavailable::reload,"Unavailable engine admitted");
                    check(!unavailable.snapshot().canStart()&&Arrays.equals(exact,backend.read()),"Unavailable engine changed save");
                    String generate="{\"schemaVersion\":2,\"family\":\"futoshiki\",\"recipeVersion\":2,\"operation\":\"generate\",\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\"}";
                    String raw=new String(PuzzleMechanicsNative.handlePracticeV2(generate.getBytes(StandardCharsets.UTF_8)),StandardCharsets.UTF_8);
                    malformed(band,seed,raw,signs[0],count);
                    String first="{\"greater\":"+signs[0].greater+",\"less\":"+signs[0].less+"}";
                    String reversed="{\"greater\":"+signs[0].less+",\"less\":"+signs[0].greater+"}";
                    NumericPracticeWire changed=new NumericPracticeWire(F,request->{
                        String reply=new String(PuzzleMechanicsNative.handlePracticeV2(request),StandardCharsets.UTF_8);
                        String asked=new String(request,StandardCharsets.UTF_8);
                        if(asked.contains("\"operation\":\"evaluate\""))reply=reply.replace(first,reversed);
                        return reply.getBytes(StandardCharsets.UTF_8);
                    });
                    reject(()->NumericPracticeSession.generate(changed,band,seed),"Changed replay clue identity admitted");
                }
                reject(()->wire.evaluate(band,initial.board.seed,new Integer[81]),"Wrong cardinality");
                System.out.println("Futoshiki "+band+" "+n+"x"+n+" accepted="+initial.board.seed+": actual signs, spoken orientation, conflict, terminal solve, replay and isolation");
            }
            check(seenGlyphs.equals(new HashSet<>(Arrays.asList("<",">","∧","∨"))),"All four actual signs not witnessed");
            System.out.println("Futoshiki 5/5 actual band/geometries passed. Host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.delete(p);}}
    }
}
