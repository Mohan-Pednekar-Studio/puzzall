package com.mohanpednekar.puzzall;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.nio.charset.StandardCharsets;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Test-only independent solver: visible rows, columns, boxes, and distinct-sum cages. */
public final class SumCagesPracticeHostSmoke {
    static final NumericPracticeFamily F=NumericPracticeFamily.SUM_CAGES;
    static boolean shares(int a,int b,int n,int[] regions,int[] cageAt){
        return a/n==b/n||a%n==b%n||regions[a]==regions[b]||cageAt[a]==cageAt[b];
    }
    static boolean feasible(Integer[] a,int n,NumericPracticeWire.SumCage cage){
        int total=0,remaining=0,used=0;
        for(int cell:cage.cells()){
            if(a[cell]==null){remaining++;continue;}
            int bit=1<<a[cell];if((used&bit)!=0)return false;used|=bit;total+=a[cell];
        }
        if(remaining==0)return total==cage.target;
        int min=0,max=0,k=remaining;
        for(int v=1;v<=n&&k>0;v++)if((used&(1<<v))==0){min+=v;k--;}
        if(k>0)return false;k=remaining;
        for(int v=n;v>=1&&k>0;v--)if((used&(1<<v))==0){max+=v;k--;}
        return total+min<=cage.target&&total+max>=cage.target;
    }
    static boolean solve(Integer[] a,int n,int[] regions,int[] cageAt,NumericPracticeWire.SumCage[] cages,int[] budget){
        if(--budget[0]<0)throw new AssertionError("Visible cage search exhausted");
        int best=-1,mask=0,width=n+1;
        for(int i=0;i<a.length;i++)if(a[i]==null){
            int allowed=(1<<(n+1))-2;
            for(int j=0;j<a.length;j++)if(a[j]!=null&&shares(i,j,n,regions,cageAt))allowed&=~(1<<a[j]);
            for(int v=1;v<=n;v++)if((allowed&(1<<v))!=0){
                a[i]=v;if(!feasible(a,n,cages[cageAt[i]]))allowed&=~(1<<v);a[i]=null;
            }
            int count=Integer.bitCount(allowed);if(count==0)return false;
            if(count<width){best=i;mask=allowed;width=count;if(count==1)break;}
        }
        if(best<0){for(NumericPracticeWire.SumCage cage:cages)if(!feasible(a,n,cage))return false;return true;}
        for(int v=1;v<=n;v++)if((mask&(1<<v))!=0){
            a[best]=v;if(solve(a,n,regions,cageAt,cages,budget))return true;a[best]=null;
        }
        return false;
    }
    public static void main(String[] args)throws Exception{
        check(F.supports("beginner")&&F.supports("easy")&&!F.supports("medium")&&!F.supports("hard")&&!F.supports("expert"),"Exact bands");
        Path root=Files.createTempDirectory("puzzall-sumcages-host-");
        try {
            NumericPracticeWire wire=new NumericPracticeWire(F);
            NumericPracticeFamily[] others={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT,NumericPracticeFamily.LATIN,NumericPracticeFamily.BINARY,NumericPracticeFamily.FUTOSHIKI,NumericPracticeFamily.SKYSCRAPERS,NumericPracticeFamily.DOTS,NumericPracticeFamily.JIGSAW_SUDOKU};
            Backend[] previous=new Backend[others.length];byte[][] bytes=new byte[others.length][];
            for(int i=0;i<others.length;i++){
                previous[i]=new Backend(root,others[i]);NumericPracticeController c=controller(new NumericPracticeWire(others[i]),previous[i]);
                c.reload();c.startNew("beginner","42",false);bytes[i]=previous[i].read();
            }
            String[] bands={"beginner","beginner","easy","easy","easy"},roots={"1","3","1","3","25"},accepted={"1","3","1","770891538066463109","25"};
            int[] sizes={6,6,6,6,9};boolean wrongSum=false;
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=roots[k];int n=sizes[k],count=n*n;
                Backend backend=new Backend(Files.createDirectory(root.resolve("sum"+k)),F);
                NumericPracticeController c=controller(wire,backend);check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing file");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                check(initial.board.size==n&&initial.board.seed.equals(accepted[k])&&initial.board.target==null,"Actual calibrated geometry/seed");
                Integer[] givens=initial.board.givens();int[] regions=initial.board.regions(),cageAt=initial.board.cageAt();
                NumericPracticeWire.SumCage[] cages=initial.board.cages();
                check(regions.length==count&&givens.length==count&&cageAt.length==count,"Actual geometry");
                for(int i=0;i<count;i++){
                    check(regions[i]==(i/n/(n==6?2:3))*(n/3)+i%n/3,"Exact classic box");
                    check(initial.board.cageRelations(i).contains("sum "+cages[cageAt[i]].target),"Spoken cage sum");
                }
                int first=cages[0].cells()[0];int[] exposed=cages[0].cells();exposed[0]=count;
                check(cages[0].cells()[0]==first,"Mutable cage cells leaked");
                Integer[] solution=givens.clone();check(solve(solution,n,regions,cageAt,cages,new int[]{1000000}),"No visible-rule solution");
                int cell=Arrays.asList(givens).indexOf(null);check(cell>=0,"No editable square");
                reject(()->c.edit(cell,0),"Zero accepted");reject(()->c.edit(cell,n+1),"Out-of-range number");
                // Actual cage arithmetic: fill a real cage with distinct
                // values whose total is wrong; undo every ordinary edit.
                outer:for(var cage:cages){
                    int[] cells=cage.cells();java.util.ArrayList<Integer> missing=new java.util.ArrayList<>();
                    java.util.Set<Integer> fixed=new java.util.HashSet<>();
                    for(int i:cells)if(givens[i]==null)missing.add(i);else fixed.add(givens[i]);
                    if(missing.isEmpty())continue;
                    java.util.ArrayList<Integer> available=new java.util.ArrayList<>();
                    for(int v=1;v<=n;v++)if(!fixed.contains(v))available.add(v);
                    for(boolean descending:new boolean[]{false,true}){
                        int total=fixed.stream().mapToInt(Integer::intValue).sum();
                        int[] values=new int[missing.size()];
                        for(int i=0;i<values.length;i++){values[i]=available.get(descending?available.size()-1-i:i);total+=values[i];}
                        if(total==cage.target)continue;
                        NumericPracticeSession conflict=null;
                        for(int i=0;i<values.length;i++)conflict=c.edit(missing.get(i),values[i]).session;
                        for(int i:cells)check(NumericPracticeWire.contains(conflict.board.conflicts(),i),"Real cage arithmetic conflict missing");
                        for(int i=0;i<values.length;i++)c.undo();
                        same(initial,c.snapshot().session);wrongSum=true;break outer;
                    }
                }
                NumericPracticeSession progress=c.edit(cell,solution[cell]).session;
                same(progress,controller(wire,backend).reload().session);same(initial,c.undo().session);
                for(int i=0;i<count;i++)if(givens[i]==null)c.edit(i,solution[i]);
                check(c.snapshot().session.board.solved&&c.snapshot().session.board.conflicts().length==0,"Real terminal solve missing");
                same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                for(int i=0;i<others.length;i++){
                    check(Arrays.equals(bytes[i],previous[i].read()),"Another practice file changed");
                    final int other=i;reject(()->NumericPracticeRecord.decode(others[other],backend.read()),"Misrouted Sum Cages record");
                }
                String req="{\"schemaVersion\":2,\"family\":\"sumCages\",\"recipeVersion\":2,\"operation\":\"generate\",\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\"}";
                String raw=new String(PuzzleMechanicsNative.handlePracticeV2(req.getBytes(StandardCharsets.UTF_8)),StandardCharsets.UTF_8);
                org.json.JSONObject malformed=new org.json.JSONObject(raw);
                malformed.getJSONObject("numeric").getJSONArray("cages").getJSONObject(0).put("operation","multiply");
                NumericPracticeWire fake=new NumericPracticeWire(F,input->malformed.toString().getBytes(StandardCharsets.UTF_8));
                reject(()->fake.generate(band,seed),"Wrong operation admitted");
                org.json.JSONObject impossible=new org.json.JSONObject(raw);
                impossible.getJSONObject("numeric").getJSONArray("cages").getJSONObject(0).put("target",0);
                reject(()->new NumericPracticeWire(F,input->impossible.toString().getBytes(StandardCharsets.UTF_8)).generate(band,seed),"Impossible sum admitted");
                org.json.JSONObject overlapping=new org.json.JSONObject(raw);
                org.json.JSONArray bad=overlapping.getJSONObject("numeric").getJSONArray("cages");
                int copied=bad.getJSONObject(1).getJSONArray("cells").getInt(0);
                bad.getJSONObject(0).getJSONArray("cells").put(0,copied);
                reject(()->new NumericPracticeWire(F,input->overlapping.toString().getBytes(StandardCharsets.UTF_8)).generate(band,seed),"Overlapping cages admitted");
                org.json.JSONObject wrongBox=new org.json.JSONObject(raw);
                wrongBox.getJSONObject("numeric").getJSONArray("regions").put(0,1);
                reject(()->new NumericPracticeWire(F,input->wrongBox.toString().getBytes(StandardCharsets.UTF_8)).generate(band,seed),"Wrong box map admitted");
                System.out.println("Sum Cages "+band+" "+n+"x"+n+" accepted="+initial.board.seed+": visible boxes and cages, terminal solve, restart, replay and isolation passed");
            }
            check(wrongSum,"Missing actual cage arithmetic witness");
            System.out.println("Sum Cages 5/5 real board witnesses, host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);}}
    }
}
