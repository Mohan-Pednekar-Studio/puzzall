package com.mohanpednekar.puzzall;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.ArrayList;
import java.util.List;
import java.nio.charset.StandardCharsets;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** Test-only mathematical solver from the displayed givens and all four edge clues. */
public final class SkyscrapersPracticeHostSmoke {
    static final NumericPracticeFamily F=NumericPracticeFamily.SKYSCRAPERS;
    static int visible(int[] line,boolean reverse){
        int count=0,highest=0;
        for(int i=0;i<line.length;i++){
            int value=line[reverse?line.length-1-i:i];
            if(value>highest){highest=value;count++;}
        }
        return count;
    }
    static boolean matches(int[] line,int[] pair){
        return (pair[0]==0||visible(line,false)==pair[0])&&(pair[1]==0||visible(line,true)==pair[1]);
    }
    static void rows(int n,int k,int[] line,Integer[] givens,int row,int mask,int[] pair,List<int[]> out){
        if(k==n){if(matches(line,pair))out.add(line.clone());return;}
        for(int v=1;v<=n;v++)if((mask&(1<<v))==0&&(givens[row*n+k]==null||givens[row*n+k]==v)){
            line[k]=v;rows(n,k+1,line,givens,row,mask|(1<<v),pair,out);
        }
    }
    static boolean solve(int row,int n,Integer[] result,List<List<int[]>> options,int[][] columns,int[] budget){
        if(--budget[0]<0)throw new AssertionError("Visible clue witness search exhausted");
        if(row==n){
            for(int c=0;c<n;c++){int[] line=new int[n];for(int r=0;r<n;r++)line[r]=result[r*n+c];
                if(!matches(line,columns[c]))return false;}
            return true;
        }
        for(int[] candidate:options.get(row)){
            boolean ok=true;
            for(int r=0;r<row;r++)for(int c=0;c<n;c++)if(result[r*n+c]==candidate[c])ok=false;
            if(!ok)continue;
            for(int c=0;c<n;c++)result[row*n+c]=candidate[c];
            if(solve(row+1,n,result,options,columns,budget))return true;
        }
        return false;
    }
    public static void main(String[] args)throws Exception{
        check(F.supports("beginner")&&F.supports("easy")&&!F.supports("medium")&&!F.supports("hard")&&!F.supports("expert"),"Exact bands");
        Path root=Files.createTempDirectory("puzzall-skyscrapers-host-");
        try{
            NumericPracticeWire wire=new NumericPracticeWire(F);
            NumericPracticeFamily[] others={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT,NumericPracticeFamily.LATIN,NumericPracticeFamily.BINARY,NumericPracticeFamily.FUTOSHIKI};
            Backend[] previous=new Backend[others.length];byte[][] bytes=new byte[others.length][];
            for(int i=0;i<others.length;i++){
                previous[i]=new Backend(root,others[i]);NumericPracticeController c=controller(new NumericPracticeWire(others[i]),previous[i]);
                c.reload();c.startNew("beginner","42",false);bytes[i]=previous[i].read();
            }
            String[] bands={"beginner","easy","easy","easy"},roots={"1","1","23","26"},accepted={"2982521431954371987","1","23","26"};
            int[] sizes={4,4,6,7};boolean[] directions=new boolean[4];
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=roots[k];
                int n=sizes[k],count=n*n;Backend backend=new Backend(Files.createDirectory(root.resolve("sky"+k)),F);
                NumericPracticeController c=controller(wire,backend);check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing file");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                check(initial.board.size==n&&initial.board.seed.equals(accepted[k]),"Actual calibrated geometry/seed");
                Integer[] givens=initial.board.givens();
                int[][] row=initial.board.rowClues(),col=initial.board.columnClues();
                List<List<int[]>> candidates=new ArrayList<>();
                for(int i=0;i<n;i++){
                    List<int[]> lines=new ArrayList<>();rows(n,0,new int[n],givens,i,0,row[i],lines);candidates.add(lines);
                    int[] edge={row[i][0],row[i][1],col[i][0],col[i][1]};
                    String[] names={"left","right","top","bottom"};
                    for(int side=0;side<4;side++)if(edge[side]>0){
                        int cell=side<2?i*n:i;
                        check(initial.board.sightlineRelations(cell).contains(edge[side]+" visible from "+names[side]),"Missing spoken clue");
                        directions[side]=true;
                    }
                }
                int saved=row[0][0];row[0][0]=n+1;check(initial.board.rowClues()[0][0]==saved,"Mutable clues leaked");
                row=initial.board.rowClues();
                Integer[] solution=new Integer[count];check(solve(0,n,solution,candidates,col,new int[]{500000}),"No visible-rule solution");
                int cell=Arrays.asList(givens).indexOf(null);check(cell>=0,"No editable square");
                reject(()->c.edit(cell,0),"Zero accepted");reject(()->c.edit(cell,n+1),"Out-of-range value");
                NumericPracticeSession progress=c.edit(cell,solution[cell]).session;
                same(progress,controller(wire,backend).reload().session);same(initial,c.undo().session);
                for(int i=0;i<count;i++)if(givens[i]==null)c.edit(i,solution[i]);
                check(c.snapshot().session.board.solved&&c.snapshot().session.board.conflicts().length==0,"Real terminal solve missing");
                NumericPracticeSession terminal=c.snapshot().session;same(terminal,controller(wire,backend).reload().session);
                same(initial,c.restart(true).session);
                for(int i=0;i<others.length;i++){
                    check(Arrays.equals(bytes[i],previous[i].read()),"Another practice file changed");
                    final int other=i;reject(()->NumericPracticeRecord.decode(others[other],backend.read()),"Misrouted SF record");
                }
                String req="{\"schemaVersion\":2,\"family\":\"skyscrapers\",\"recipeVersion\":2,\"operation\":\"generate\",\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\"}";
                String raw=new String(PuzzleMechanicsNative.handlePracticeV2(req.getBytes(StandardCharsets.UTF_8)),StandardCharsets.UTF_8);
                org.json.JSONObject malformed=new org.json.JSONObject(raw);malformed.getJSONObject("numeric").getJSONArray("rowClues").getJSONArray(0).put(0,n+1);
                NumericPracticeWire fake=new NumericPracticeWire(F,input->malformed.toString().getBytes(StandardCharsets.UTF_8));
                reject(()->fake.generate(band,seed),"Invalid edge clue admitted");
                System.out.println("Skyscrapers "+band+" "+n+"x"+n+" accepted="+initial.board.seed+": visible clues, solve, restart, replay and isolation passed");
            }
            for(boolean direction:directions)check(direction,"Missing witness for one edge");
            System.out.println("Skyscrapers 4/4 real board witnesses, host only.");
        }finally{
            try(java.util.stream.Stream<Path> paths=Files.walk(root)){
                for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);
            }
        }
    }
}
