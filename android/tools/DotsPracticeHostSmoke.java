package com.mohanpednekar.puzzall;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.ArrayList;
import java.util.List;
import java.nio.charset.StandardCharsets;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Solve exclusively from displayed givens and every adjacent edge, including no dot. */
public final class DotsPracticeHostSmoke {
    static final NumericPracticeFamily F=NumericPracticeFamily.DOTS;
    static int dot(int a,int b){
        if(Math.abs(a-b)==1)return 1;
        return Math.max(a,b)==2*Math.min(a,b)?2:0;
    }
    static void rows(int n,int k,int[] line,Integer[] givens,int row,int mask,int[] layout,List<int[]> out){
        if(k==n){out.add(line.clone());return;}
        for(int v=1;v<=n;v++)if((mask&(1<<v))==0&&(givens[row*n+k]==null||givens[row*n+k]==v)&&
            (k==0||dot(line[k-1],v)==layout[row*n+k-1]%3)){
            line[k]=v;rows(n,k+1,line,givens,row,mask|(1<<v),layout,out);
        }
    }
    static boolean solve(int row,int n,Integer[] result,List<List<int[]>> options,int[] layout,int[] budget){
        if(--budget[0]<0)throw new AssertionError("Visible edge search exhausted");
        if(row==n)return true;
        for(int[] candidate:options.get(row)){
            boolean ok=true;
            for(int c=0;c<n;c++){
                for(int r=0;r<row;r++)if(result[r*n+c]==candidate[c])ok=false;
                if(row>0&&dot(result[(row-1)*n+c],candidate[c])!=layout[(row-1)*n+c]/3)ok=false;
            }
            if(!ok)continue;
            for(int c=0;c<n;c++)result[row*n+c]=candidate[c];
            if(solve(row+1,n,result,options,layout,budget))return true;
        }
        return false;
    }
    public static void main(String[] args)throws Exception{
        check(F.supports("beginner")&&F.supports("easy")&&!F.supports("medium")&&!F.supports("hard")&&!F.supports("expert"),"Exact bands");
        Path root=Files.createTempDirectory("puzzall-dots-host-");
        try{
            NumericPracticeWire wire=new NumericPracticeWire(F);
            NumericPracticeFamily[] others={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT,NumericPracticeFamily.LATIN,NumericPracticeFamily.BINARY,NumericPracticeFamily.FUTOSHIKI,NumericPracticeFamily.SKYSCRAPERS};
            Backend[] previous=new Backend[others.length];byte[][] bytes=new byte[others.length][];
            for(int i=0;i<others.length;i++){
                previous[i]=new Backend(root,others[i]);NumericPracticeController c=controller(new NumericPracticeWire(others[i]),previous[i]);
                c.reload();c.startNew("beginner","42",false);bytes[i]=previous[i].read();
            }
            String[] bands={"beginner","beginner","beginner","easy","easy","easy","easy"},roots={"1","3","23","1","10","23","66"};
            String[] accepted={"1","3","13493201453067590443","1","10","23","66"};
            int[] sizes={4,5,4,6,7,5,4};boolean[] kinds=new boolean[3];
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=roots[k];int n=sizes[k],count=n*n;
                Backend backend=new Backend(Files.createDirectory(root.resolve("dots"+k)),F);
                NumericPracticeController c=controller(wire,backend);check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing file");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                check(initial.board.size==n&&initial.board.seed.equals(accepted[k]),"Actual calibrated geometry/seed");
                Integer[] givens=initial.board.givens();int[] layout=initial.board.dotLayout();
                check(layout.length==count,"Actual geometry");
                List<List<int[]>> candidates=new ArrayList<>();
                for(int i=0;i<n;i++){
                    List<int[]> lines=new ArrayList<>();rows(n,0,new int[n],givens,i,0,layout,lines);candidates.add(lines);
                }
                for(int i=0;i<count;i++){
                    if(i%n<n-1){int code=layout[i]%3;kinds[code]=true;String label=code==1?"white dot, consecutive":code==2?"black dot, double":"no dot, neither consecutive nor double";
                        check(initial.board.dotRelations(i).contains("right: "+label)&&initial.board.dotRelations(i+1).contains("left: "+label),"Spoken horizontal edge");}
                    if(i/n<n-1){int code=layout[i]/3;kinds[code]=true;String label=code==1?"white dot, consecutive":code==2?"black dot, double":"no dot, neither consecutive nor double";
                        check(initial.board.dotRelations(i).contains("below: "+label)&&initial.board.dotRelations(i+n).contains("above: "+label),"Spoken vertical edge");}
                }
                int saved=layout[0];layout[0]=9;check(initial.board.dotLayout()[0]==saved,"Mutable layout leaked");layout=initial.board.dotLayout();
                Integer[] solution=new Integer[count];check(solve(0,n,solution,candidates,layout,new int[]{500000}),"No visible-rule solution");
                int cell=Arrays.asList(givens).indexOf(null);check(cell>=0,"No editable square");
                reject(()->c.edit(cell,0),"Zero accepted");reject(()->c.edit(cell,n+1),"Out-of-range value");
                NumericPracticeSession progress=c.edit(cell,solution[cell]).session;
                same(progress,controller(wire,backend).reload().session);same(initial,c.undo().session);
                for(int i=0;i<count;i++)if(givens[i]==null)c.edit(i,solution[i]);
                check(c.snapshot().session.board.solved&&c.snapshot().session.board.conflicts().length==0,"Real terminal solve missing");
                same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                for(int i=0;i<others.length;i++){
                    check(Arrays.equals(bytes[i],previous[i].read()),"Another practice file changed");
                    final int other=i;reject(()->NumericPracticeRecord.decode(others[other],backend.read()),"Misrouted Dots record");
                }
                String req="{\"schemaVersion\":2,\"family\":\"dots\",\"recipeVersion\":2,\"operation\":\"generate\",\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\"}";
                String raw=new String(PuzzleMechanicsNative.handlePracticeV2(req.getBytes(StandardCharsets.UTF_8)),StandardCharsets.UTF_8);
                org.json.JSONObject malformed=new org.json.JSONObject(raw);malformed.getJSONObject("numeric").getJSONArray("dotLayout").put(n-1,1);
                NumericPracticeWire fake=new NumericPracticeWire(F,input->malformed.toString().getBytes(StandardCharsets.UTF_8));
                reject(()->fake.generate(band,seed),"Outward dot admitted");
                System.out.println("Dots "+band+" "+n+"x"+n+" accepted="+initial.board.seed+": visible edges, solve, restart, replay and isolation passed");
            }
            for(boolean kind:kinds)check(kind,"Missing visible edge type witness");
            System.out.println("Dots 7/7 real board witnesses, host only.");
        }finally{
            try(java.util.stream.Stream<Path> paths=Files.walk(root)){
                for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);
            }
        }
    }
}
