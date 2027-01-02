package com.mohanpednekar.puzzall;

import java.util.*;
import java.nio.file.*;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

public final class ExpandedNumericPracticeHostSmoke {
    public static void main(String[] args)throws Exception {
        NumericPracticeCapabilities.requireAvailable();
        byte[] descriptor=PuzzleMechanicsNative.readPracticeCapabilitiesV1();
        Map<String,Set<String>> bands=NumericPracticeCapabilities.parse(descriptor);
        String raw=new String(descriptor,java.nio.charset.StandardCharsets.UTF_8);
        reject(()->NumericPracticeCapabilities.parse(raw.replace("\"schemaVersion\":1","\"schemaVersion\":\"1\"").getBytes(java.nio.charset.StandardCharsets.UTF_8)),"Noninteger schema");
        reject(()->NumericPracticeCapabilities.parse(new byte[]{123,125}),"Missing catalogue");
        reject(()->NumericPracticeCapabilities.parse(raw.replace("\"id\":\"takuzu\"","\"id\":\"binaryPuzzle\"").getBytes(java.nio.charset.StandardCharsets.UTF_8)),"Missing released route");
        check(bands.size()==15,"All actual renderers have a qualified route");
        check(bands.values().stream().mapToInt(Set::size).sum()==55,"Exact 55 family-band routes");
        String[][] fixtures={
            {"MAGIC","medium","3233525438824603705","4"},
            {"MAGIC","hard","12648430","4"},
            {"MAGIC","expert","6674314954967342638","4"},
            {"KNIGHT","expert","7100852740393843128","6"},
            {"BINARY","hard","12648430","12"},
            {"BINARY","expert","6674314954967342638","12"},
            {"FUTOSHIKI","medium","12648430","6"},
            {"FUTOSHIKI","hard","12648430","7"},
            {"SKYSCRAPERS","medium","7443394777625878551","5"},
            {"SKYSCRAPERS","hard","12648430","7"},
            {"SKYSCRAPERS","expert","7443394777625878551","7"},
            {"CAGE_MATH","medium","5930393134370291179","5"},
            {"CAGE_MATH","hard","16608084399260703952","6"},
            {"SUM_CAGES","medium","13310642867733152130","9"},
            {"SUM_CAGES","hard","13310642867733152130","9"},
            {"JIGSAW_SUDOKU","medium","16608084399260703952","8"},
            {"JIGSAW_SUDOKU","hard","13310642867733152130","9"},
            {"DOTS","medium","11271942092299824921","7"}
        };
        Path root=Files.createTempDirectory("puzzall-expanded-bands-");
        try {
            for(String[] f:fixtures){
                NumericPracticeFamily family=NumericPracticeFamily.valueOf(f[0]);
                NumericPracticeWire wire=new NumericPracticeWire(family);
                Backend backend=new Backend(Files.createDirectory(root.resolve(f[0]+"-"+f[1])),family);
                NumericPracticeController c=controller(wire,backend);
                check(c.reload().status==NumericPracticeController.Status.MISSING,"Initial store");
                NumericPracticeSession start=c.startNew(f[1],f[2],false).session;
                check(start.board.size==Integer.parseInt(f[3])&&start.board.seed.equals(f[2]),"Actual accepted geometry");
                int cell=-1;for(int i=0;i<start.entries().length;i++)if(start.entries()[i]==null){cell=i;break;}
                check(cell>=0,"Editable square");
                NumericPracticeSession changed=c.edit(cell,start.board.symbols()[0]).session;
                same(changed,controller(wire,backend).reload().session);
                if(family==NumericPracticeFamily.CAGE_MATH){
                    check(Arrays.stream(start.board.cages()).anyMatch(cage->cage.cells().length>=4),"Genuine larger cages");
                    c.previewCheck(); // Same input-only count contract as lower bands.
                }
                same(start,c.undo().session);
                c.edit(cell,start.board.symbols()[0]);
                same(start,c.restart(true).session);
                byte[] bytes=backend.read();
                check(Arrays.equals(bytes,NumericPracticeRecord.decode(family,bytes).encode()),"Canonical record");
                System.out.println(family.wireName+" "+f[1]+" actual shared generation/replay/edit/undo passed.");
            }
            // Review-found real 7×7 fixture: exercise both bounded Check
            // operations through JNI and the durable consumer, not a mock.
            NumericPracticeFamily family=NumericPracticeFamily.CAGE_MATH;
            NumericPracticeWire wire=new NumericPracticeWire(family);
            Backend backend=new Backend(Files.createDirectory(root.resolve("CAGE_MATH-hard-7")),family);
            NumericPracticeController c=controller(wire,backend);
            c.reload();
            NumericPracticeSession start=c.startNew("hard","8680445821701490871",false).session;
            check(start.board.size==7,"Real accepted 7×7 board");
            int edit=-1;for(int i=0;i<start.entries().length;i++)if(start.entries()[i]==null){edit=i;break;}
            check(edit>=0,"Actual editable cell");
            NumericPracticeController.CheckReport wrong=null;
            for(int value:start.board.symbols()){
                c.edit(edit,value);
                NumericPracticeController.CheckReport report=c.previewCheck();
                if(report.wrongCount==1){wrong=report;break;}
            }
            check(wrong!=null,"Actual wrong entered value");
            same(start,c.removeChecked(wrong,true).session);
            same(start,controller(wire,backend).reload().session);
            System.out.println("7×7 Cage Math genuine Check and confirmed removal passed.");
        }finally{
            try(java.util.stream.Stream<Path> paths=Files.walk(root)){paths.sorted(Comparator.reverseOrder()).forEach(p->{try{Files.deleteIfExists(p);}catch(Exception e){throw new RuntimeException(e);}});}
        }
        System.out.println("18/18 new bands, actual JNI/consumer/record proof.");
    }
}
