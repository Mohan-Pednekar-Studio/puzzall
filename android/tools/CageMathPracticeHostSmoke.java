package com.mohanpednekar.puzzall;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Host-only independent solver for the public arithmetic clues and Latin rows/columns. */
public final class CageMathPracticeHostSmoke {
    static final NumericPracticeFamily F=NumericPracticeFamily.CAGE_MATH;
    static boolean target(int[] v, NumericPracticeWire.SumCage c){
        switch(c.operation){
            case "add":return Arrays.stream(v).sum()==c.target;
            case "multiply":return Arrays.stream(v).reduce(1,(a,b)->a*b)==c.target;
            case "subtract":return Math.abs(v[0]-v[1])==c.target;
            case "divide":int lo=Math.min(v[0],v[1]),hi=Math.max(v[0],v[1]);return hi%lo==0&&hi/lo==c.target;
            default:throw new AssertionError("operation");
        }
    }
    static boolean feasible(Integer[] a,int n,NumericPracticeWire.SumCage c,int[] cells,int[] v,int k){
        if(k==cells.length)return target(v,c);
        int cell=cells[k];
        if(a[cell]!=null){v[k]=a[cell];return feasible(a,n,c,cells,v,k+1);}
        for(int d=1;d<=n;d++){v[k]=d;if(feasible(a,n,c,cells,v,k+1))return true;}
        return false;
    }
    static int count(Integer[] a,int n,int[] cageAt,NumericPracticeWire.SumCage[] cages,int[] budget,Integer[][] answer){
        if(--budget[0]<0)throw new AssertionError("visible solver budget");
        int best=-1,mask=0,width=n+1;
        for(int i=0;i<a.length;i++)if(a[i]==null){
            int allowed=(1<<(n+1))-2;
            for(int j=0;j<a.length;j++)if(a[j]!=null&&(i/n==j/n||i%n==j%n))allowed&=~(1<<a[j]);
            var c=cages[cageAt[i]];
            for(int d=1;d<=n;d++)if((allowed&(1<<d))!=0){
                a[i]=d;if(!feasible(a,n,c,c.cells(),new int[c.cells().length],0))allowed&=~(1<<d);a[i]=null;
            }
            int size=Integer.bitCount(allowed);if(size==0)return 0;
            if(size<width){width=size;best=i;mask=allowed;}
        }
        if(best<0){
            for(var c:cages)if(!feasible(a,n,c,c.cells(),new int[c.cells().length],0))return 0;
            answer[0]=a.clone();return 1;
        }
        int total=0;
        for(int d=1;d<=n;d++)if((mask&(1<<d))!=0){
            a[best]=d;total+=count(a,n,cageAt,cages,budget,answer);a[best]=null;
            if(total>=2)break;
        }
        return total;
    }
    public static void main(String[] args)throws Exception{
        check(F.supports("beginner")&&F.supports("easy")&&F.supports("medium")&&F.supports("hard")&&!F.supports("expert"),"exact bands");
        Path root=Files.createTempDirectory("puzzall-cage-math-host-");
        try {
            NumericPracticeWire wire=new NumericPracticeWire(F);
            Backend prior=new Backend(root,NumericPracticeFamily.SUM_CAGES);
            NumericPracticeController priorController=controller(new NumericPracticeWire(NumericPracticeFamily.SUM_CAGES),prior);
            priorController.reload();priorController.startNew("beginner","1",false);byte[] priorBytes=prior.read();
            Backend independent=new Backend(root,F);
            NumericPracticeController independentController=controller(wire,independent);independentController.reload();
            independentController.startNew("beginner","1",false);
            check(Arrays.equals(priorBytes,prior.read()),"other family persisted bytes changed");
            check(!prior.path.equals(independent.path),"storage identity collision");
            String[] bands={"beginner","beginner","easy","easy","easy","easy","easy","easy","easy","easy","easy"};
            String[] roots={"1","3","1","25","42","597","3","9","10","15","26"};
            String[] seeds={"1","3","1","748012510176087423","42","597","770891538066463109","9","10","15","26"};
            int[] sizes={4,4,4,4,5,6,6,5,7,7,7};Set<String> ops=new HashSet<>();
            for(int k=0;k<roots.length;k++){
                Backend storage=new Backend(Files.createDirectory(root.resolve("case"+k)),F);
                NumericPracticeController c=controller(wire,storage);
                check(c.reload().status==NumericPracticeController.Status.MISSING,"missing file");
                NumericPracticeSession initial=c.startNew(bands[k],roots[k],false).session;
                var board=initial.board;int n=sizes[k];check(board.size==n&&board.seed.equals(seeds[k])&&board.regions()==null,"actual Latin geometry and seed");
                var cages=board.cages();int[] cageAt=board.cageAt();Integer[] givens=board.givens();
                if(k>=6)check(Arrays.stream(cages).mapToInt(cage->cage.cells().length).max().orElseThrow()==4,"actual folded four-member cage");
                reject(()->wire.evaluate("beginner",board.seed,new Integer[49]),"Beginner 7x7 remains invalid");
                reject(()->wire.evaluate("easy",board.seed,new Integer[64]),"Solar 8x8 remains invalid");
                for(var cage:cages){ops.add(cage.operation);check(!cage.glyph().isEmpty(),"visible clue");}
                for(int i=0;i<givens.length;i++)check(board.cageRelations(i).contains(cages[cageAt[i]].spoken()+" "+cages[cageAt[i]].target),"accessible arithmetic clue");
                Integer[][] answer=new Integer[1][];
                check(count(givens.clone(),n,cageAt,cages,new int[]{1000000},answer)==1,"unique public-rule solution");
                int first=Arrays.asList(givens).indexOf(null);check(first>=0,"editable first");
                reject(()->c.edit(first,0),"zero");reject(()->c.edit(first,n+1),"out of range");
                NumericPracticeSession progress=c.edit(first,answer[0][first]).session;
                same(progress,controller(wire,storage).reload().session);same(initial,c.undo().session);
                c.edit(first,answer[0][first]);byte[] preRestart=storage.read();int restartWrites=storage.writes;
                reject(()->c.restart(false),"restart without explicit confirmation");
                check(storage.writes==restartWrites&&Arrays.equals(preRestart,storage.read()),"unconfirmed restart changed save");
                same(initial,c.restart(true).session);
                byte[] initialBytes=storage.read();
                NumericPracticeController.CheckReport empty=c.previewCheck();
                int initialWrites=storage.writes;check(empty.wrongCount==0,"empty Check count");
                c.removeChecked(empty,true);check(storage.writes==initialWrites&&Arrays.equals(initialBytes,storage.read()),"zero count must not write");
                int second=-1,third=-1;
                for(int i=first+1;i<givens.length;i++)if(givens[i]==null){if(second<0)second=i;else{third=i;break;}}
                check(second>=0&&third>=0,"three editable cells");final int wrongA=second,wrongB=third;
                c.edit(first,answer[0][first]);c.edit(wrongA,answer[0][wrongA]%n+1);c.edit(wrongB,answer[0][wrongB]%n+1);
                byte[] beforeCheck=storage.read();NumericPracticeSession beforeCheckState=c.snapshot().session;int beforeWrites=storage.writes;
                NumericPracticeController.CheckReport report=c.previewCheck();
                check(report.wrongCount==2&&storage.writes==beforeWrites&&Arrays.equals(beforeCheck,storage.read()),"Check count only; Keep does not write");
                if(k==0){
                    String[] badPreview={"{\"schemaVersion\":1,\"wrongCount\":2,\"indices\":[1]}",
                        "{\"schemaVersion\":1,\"wrongCount\":2,\"wrongCount\":1}",
                        "{\"schemaVersion\":1,\"wrongCount\":false}",
                        "{\"schemaVersion\":1,\"wrongCount\":2.0}",
                        "{\"schemaVersion\":1,\"wrongCount\":4}"};
                    for(String bad:badPreview){
                        var badController=new NumericPracticeController(wire,new NumericPracticeStore(wire,storage),
                            new NumericPracticeCheckWire(input->bad.getBytes(java.nio.charset.StandardCharsets.UTF_8)));
                        badController.reload();reject(()->badController.previewCheck(),"malformed preview");
                    }
                    var before=beforeCheckState.entries();
                    Integer[] changed=before.clone();changed[wrongA]=null;changed[wrongB]=null;changed[first]=answer[0][first]%n+1;
                    String badRemoval="{\"schemaVersion\":1,\"entries\":"+Arrays.toString(changed).replace(" ","")+"}";
                    var badController=new NumericPracticeController(wire,new NumericPracticeStore(wire,storage),
                        new NumericPracticeCheckWire(input->{
                            String request=new String(input,java.nio.charset.StandardCharsets.UTF_8);
                            return (request.contains("\"operation\":\"check\"")?"{\"schemaVersion\":1,\"wrongCount\":2}":badRemoval)
                                .getBytes(java.nio.charset.StandardCharsets.UTF_8);
                        }));
                    badController.reload();var badReport=badController.previewCheck();
                    reject(()->badController.removeChecked(badReport,true),"removal supplied new digit");
                    check(storage.writes==beforeWrites&&Arrays.equals(beforeCheck,storage.read()),"malformed response mutated durable record");
                }
                reject(()->c.removeChecked(report,false),"unconfirmed removal");
                check(storage.writes==beforeWrites&&Arrays.equals(beforeCheck,storage.read()),"unconfirmed changed record");
                NumericPracticeController another=controller(wire,storage);another.reload();
                reject(()->another.removeChecked(report,true),"cross-controller report");
                NumericPracticeSession removed=c.removeChecked(report,true).session;
                check(storage.writes==beforeWrites+1&&removed.entries()[first].equals(answer[0][first])&&removed.entries()[wrongA]==null&&removed.entries()[wrongB]==null,"one write; only wrong entries cleared");
                reject(()->c.removeChecked(report,true),"replayed stale report");
                same(removed,controller(wire,storage).reload().session);
                same(beforeCheckState,c.undo().session);check(Arrays.equals(beforeCheck,storage.read()),"one batch Undo restores exact bytes");
                check(c.undo().session.entries()[wrongB]==null,"earlier single-cell Undo preserved");
                NumericPracticeController.CheckReport stale=c.previewCheck();c.edit(wrongA,null);
                byte[] afterChange=storage.read();int afterWrites=storage.writes;
                reject(()->c.removeChecked(stale,true),"changed preview rejected");
                check(storage.writes==afterWrites&&Arrays.equals(afterChange,storage.read()),"stale removal wrote");
                c.edit(wrongA,answer[0][wrongA]%n+1);NumericPracticeController.CheckReport external=c.previewCheck();
                another.reload();another.edit(wrongB,answer[0][wrongB]%n+1);
                byte[] externalBytes=storage.read();int externalWrites=storage.writes;
                reject(()->c.removeChecked(external,true),"external record CAS");
                check(c.snapshot().status==NumericPracticeController.Status.NEEDS_RELOAD&&storage.writes==externalWrites&&Arrays.equals(externalBytes,storage.read()),"external CAS preserved and reload required");
                c.reload();same(initial,c.restart(true).session);check(Arrays.equals(initialBytes,storage.read()),"canonical restart bytes");
                for(int i=0;i<givens.length;i++)if(givens[i]==null)c.edit(i,answer[0][i]);
                check(c.snapshot().session.board.solved,"terminal solve");same(c.snapshot().session,controller(wire,storage).reload().session);
                // Engine-shaped adversarial fixtures may not invent a box,
                // unrecognized operation, impossible target or overlapping cage.
                String band=bands[k], seed=roots[k];
                String raw=new String(com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative.handlePracticeV2(
                    ("{\"schemaVersion\":2,\"operation\":\"generate\",\"family\":\"cageMath\",\"recipeVersion\":2,\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\"}").getBytes(java.nio.charset.StandardCharsets.UTF_8)),
                    java.nio.charset.StandardCharsets.UTF_8);
                org.json.JSONObject missing=new org.json.JSONObject(raw);missing.getJSONObject("numeric").put("regions",new org.json.JSONArray());
                reject(()->new NumericPracticeWire(F,input->missing.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8)).generate(band,seed),"invented region");
                org.json.JSONObject op=new org.json.JSONObject(raw);op.getJSONObject("numeric").getJSONArray("cages").getJSONObject(0).put("operation","unknown");
                reject(()->new NumericPracticeWire(F,input->op.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8)).generate(band,seed),"unsupported operation");
                if(k==0||k>=6){
                    org.json.JSONObject tooWide=new org.json.JSONObject(raw);
                    // Negative parser-only input: a complete connected partition with
                    // otherwise valid arithmetic, isolating the oversized member bound.
                    int oversized=k==0?4:5;
                    var partition=new org.json.JSONArray();
                    var firstMembers=new org.json.JSONArray();
                    for(int i=0;i<oversized;i++)firstMembers.put(i);
                    partition.put(new org.json.JSONObject().put("cells",firstMembers).put("operation","add").put("target",oversized));
                    for(int i=oversized;i<n*n;i++)partition.put(new org.json.JSONObject().put("cells",new org.json.JSONArray().put(i)).put("operation","add").put("target",1));
                    tooWide.getJSONObject("numeric").put("cages",partition);
                    try {
                        new NumericPracticeWire(F,input->tooWide.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8)).generate(band,seed);
                        throw new AssertionError("oversized cage accepted");
                    } catch(IllegalStateException expected) {
                        check("Wrong array length".equals(expected.getMessage()),"oversized cage must fail its member bound");
                    }
                }
                org.json.JSONObject invalid=new org.json.JSONObject(raw);invalid.getJSONObject("numeric").getJSONArray("cages").getJSONObject(0).put("target",0);
                reject(()->new NumericPracticeWire(F,input->invalid.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8)).generate(band,seed),"impossible target");
                System.out.println("Cage Math "+bands[k]+" root "+roots[k]+" "+n+"x"+n+" solved and restored");
            }
            check(ops.equals(Set.of("add","subtract","multiply","divide")),"all four operations measured");
            check(Arrays.equals(priorBytes,prior.read()),"prior save mutated");
        } finally {try(var paths=Files.walk(root)){for(Path path:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(path);}}
    }
}
