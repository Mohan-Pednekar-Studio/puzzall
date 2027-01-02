package com.mohanpednekar.puzzall;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.EnumSet;
import java.util.HashSet;
import java.util.Set;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Actual shared-engine witnesses and product input/CAS/replay, not Android UI proof. */
public final class MarkGridPracticeHostSmoke {
    public static void main(String[] args)throws Exception{
        check(args.length==1,"Expected temporary shared-engine witness file");
        Path root=Files.createTempDirectory("puzzall-mark-grid-");
        Set<String> actual=new HashSet<>();
        try{
            for(String line:Files.readAllLines(Path.of(args[0]))){
                String[] fields=line.split("\t",-1);
                check(fields.length==6,"Wrong fixture shape");
                NumericPracticeFamily family=null;
                for(NumericPracticeFamily candidate:NumericPracticeFamily.values())if(candidate.wireName.equals(fields[0]))family=candidate;
                check(family!=null&&family.usesMarkGrid(),"Invalid fixture family");
                final NumericPracticeFamily route=family;
                String band=fields[1],rootSeed=fields[2],accepted=fields[3];int size=Integer.parseInt(fields[4]);
                check(actual.add(route.wireName+"/"+band)&&route.supports(band),"Duplicate or unqualified fixture");
                int[] solution=Arrays.stream(fields[5].split(",")).mapToInt(Integer::parseInt).toArray();
                check(solution.length==size*size,"Wrong solution size");
                NumericPracticeWire wire=new NumericPracticeWire(route);
                Path dir=Files.createDirectory(root.resolve(route.wireName+"-"+band));
                Backend backend=new Backend(dir,route);
                NumericPracticeController c=controller(wire,backend);
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Wrong initial gate");
                NumericPracticeSession initial=c.startNew(band,rootSeed,false).session;
                check(initial.board.seed.equals(accepted)&&initial.board.size==size&&!initial.board.solved,"Actual accepted board changed");
                check(Arrays.equals(initial.board.symbols(),new int[]{0,1}),"Wrong palette");
                check(initial.board.markRelations(0)!=null,"Missing accessible clue relation");
                if(route==NumericPracticeFamily.NONOGRAM){
                    check(initial.board.rowClues().length==size&&initial.board.columnClues().length==size,"Missing run clues");
                    check(initial.board.markLayout()==null&&initial.board.litCells()==null,"Foreign mark metadata");
                }
                if(route==NumericPracticeFamily.LIGHT_UP)check(initial.board.markLayout().length==size*size&&initial.board.litCells()!=null,"Missing light geometry");
                if(route==NumericPracticeFamily.LONE_NUMBERS)check(initial.board.markLayout().length==size*size,"Missing printed clues");
                Integer[] givens=initial.board.givens();
                int edit=-1,one=-1,locked=-1;
                for(int i=0;i<givens.length;i++){
                    if(givens[i]!=null){locked=i;continue;}
                    if(solution[i]==0)edit=i;else one=i;
                }
                check(edit>=0&&one>=0,"Missing visible editable mark witnesses");
                final int cell=edit,filled=one;
                if(locked>=0){final int idx=locked;reject(()->c.edit(idx,null),"Locked mark clue changed");}
                reject(()->c.edit(cell,2),"Unknown mark accepted");
                NumericPracticeSession crossed=c.edit(cell,0).session;
                check(crossed.entries()[cell]==0,"Cross/keep collapsed into blank");
                same(crossed,controller(wire,backend).reload().session);
                same(initial,c.undo().session);
                NumericPracticeSession marked=c.edit(filled,1).session;
                check(marked.entries()[filled]==1,"Filled mark missing");
                same(marked,controller(wire,backend).reload().session);
                same(initial,c.restart(true).session);
                // Feed only ordinary legal user edits. Unmarked solution zeroes
                // remain nil, matching native semantics; no solver in the app.
                for(int i=0;i<solution.length;i++)if(givens[i]==null&&solution[i]==1&&!c.snapshot().session.board.solved)c.edit(i,1);
                NumericPracticeSession solved=c.snapshot().session;
                check(solved.board.solved&&!c.snapshot().canUndo()&&!c.snapshot().canEdit(cell),"Terminal board not frozen");
                same(solved,controller(wire,backend).reload().session);
                same(initial,c.restart(true).session);
                byte[] intact=backend.read();
                NumericPracticeWire malicious=new NumericPracticeWire(route,request->new String(PuzzleMechanicsNative.handlePracticeV2(request),java.nio.charset.StandardCharsets.UTF_8)
                    .replace("\"markGrid\":{","\"markGrid\":{\"solution\":[1],").getBytes(java.nio.charset.StandardCharsets.UTF_8));
                reject(()->controller(malicious,backend).reload(),"Answer field admitted");
                check(Arrays.equals(intact,backend.read()),"Rejected response mutated record");
                System.out.println(route.wireName+" "+band+" "+size+"×"+size+": shared marks, actual replay, undo, restart and terminal board passed.");
            }
            Set<String> expected=new HashSet<>();
            for(NumericPracticeFamily route:NumericPracticeFamily.values())if(route.usesMarkGrid()&&route!=NumericPracticeFamily.MINE)
                for(String band:new String[]{"beginner","easy","medium","hard","expert"})if(route.supports(band))expected.add(route.wireName+"/"+band);
            check(expected.equals(actual)&&actual.size()==12,"Missing exact 12 family-band witnesses");
            System.out.println("12/12 marked family-band routes, actual host JNI and durable input records; no Android device claim.");
        }finally{
            try(java.util.stream.Stream<Path> paths=Files.walk(root)){paths.sorted(java.util.Comparator.reverseOrder()).forEach(p->{try{Files.deleteIfExists(p);}catch(Exception e){throw new RuntimeException(e);}});}
        }
    }
}
