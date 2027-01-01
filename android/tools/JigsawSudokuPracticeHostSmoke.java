package com.mohanpednekar.puzzall;

import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;
import java.util.Locale;
import java.nio.charset.StandardCharsets;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import static com.mohanpednekar.puzzall.MagicPracticeHostSmoke.*;

/** A test-only independent solver using only visible irregular region IDs and givens. */
public final class JigsawSudokuPracticeHostSmoke {
    static final NumericPracticeFamily F=NumericPracticeFamily.JIGSAW_SUDOKU;
    static boolean shares(int a,int b,int n,int[] regions){return a/n==b/n||a%n==b%n||regions[a]==regions[b];}
    static boolean solve(Integer[] entries,int n,int[] regions,int[] budget){
        if(--budget[0]<0)throw new AssertionError("Visible-region search exhausted");
        int best=-1,mask=0,width=n+1;
        for(int i=0;i<entries.length;i++)if(entries[i]==null){
            int available=(1<<(n+1))-2;
            for(int j=0;j<entries.length;j++)if(entries[j]!=null&&shares(i,j,n,regions))available&=~(1<<entries[j]);
            int count=Integer.bitCount(available);if(count==0)return false;
            if(count<width){best=i;mask=available;width=count;if(count==1)break;}
        }
        if(best<0)return true;
        for(int v=1;v<=n;v++)if((mask&(1<<v))!=0){
            entries[best]=v;if(solve(entries,n,regions,budget))return true;entries[best]=null;
        }
        return false;
    }
    public static void main(String[] args)throws Exception{
        check(F.supports("beginner")&&F.supports("easy")&&!F.supports("medium")&&!F.supports("hard")&&!F.supports("expert"),"Exact bands");
        check("Jigsaw Number Place".equals(F.displayName(Locale.JAPAN))&&"Jigsaw Sudoku".equals(F.displayName(Locale.US)),"Market naming");
        Path root=Files.createTempDirectory("puzzall-jigsaw-host-");
        try {
            NumericPracticeWire wire=new NumericPracticeWire(F);
            NumericPracticeFamily[] others={NumericPracticeFamily.MAGIC,NumericPracticeFamily.SUDOKU,NumericPracticeFamily.KNIGHT,NumericPracticeFamily.LATIN,NumericPracticeFamily.BINARY,NumericPracticeFamily.FUTOSHIKI,NumericPracticeFamily.SKYSCRAPERS,NumericPracticeFamily.DOTS};
            Backend[] previous=new Backend[others.length];byte[][] bytes=new byte[others.length][];
            for(int i=0;i<others.length;i++){
                previous[i]=new Backend(root,others[i]);NumericPracticeController c=controller(new NumericPracticeWire(others[i]),previous[i]);
                c.reload();c.startNew("beginner","42",false);bytes[i]=previous[i].read();
            }
            String[] bands={"beginner","beginner","easy","easy","easy","easy"},roots={"1","3","1","3","9","37"},accepted={"1","3","1","5875619267695600149","9","37"};
            int[] sizes={6,6,6,6,7,8};boolean regionOnly=false;
            for(int k=0;k<bands.length;k++){
                String band=bands[k],seed=roots[k];int n=sizes[k],count=n*n;
                Backend backend=new Backend(Files.createDirectory(root.resolve("jigsaw"+k)),F);
                NumericPracticeController c=controller(wire,backend);check(c.reload().status==NumericPracticeController.Status.MISSING,"Missing file");
                NumericPracticeSession initial=c.startNew(band,seed,false).session;
                check(initial.board.size==n&&initial.board.seed.equals(accepted[k])&&initial.board.target==null,"Actual calibrated geometry/seed");
                Integer[] givens=initial.board.givens();int[] regions=initial.board.regions();
                check(regions.length==count&&givens.length==count,"Actual geometry");
                int saved=regions[0];regions[0]=n;check(initial.board.regions()[0]==saved,"Mutable region leaked");regions=initial.board.regions();
                Integer[] solution=givens.clone();check(solve(solution,n,regions,new int[]{500000}),"No visible-rule solution");
                int cell=Arrays.asList(givens).indexOf(null);check(cell>=0,"No editable square");
                reject(()->c.edit(cell,0),"Zero accepted");reject(()->c.edit(cell,n+1),"Out-of-range number");
                outer:for(int i=0;i<count;i++)if(givens[i]==null)for(int j=0;j<count;j++)
                    if(givens[j]!=null&&regions[i]==regions[j]&&i/n!=j/n&&i%n!=j%n){
                        NumericPracticeSession conflict=c.edit(i,givens[j]).session;
                        check(NumericPracticeWire.contains(conflict.board.conflicts(),i)&&NumericPracticeWire.contains(conflict.board.conflicts(),j),"Irregular-region-only conflict missing");
                        same(initial,c.undo().session);regionOnly=true;break outer;
                    }
                NumericPracticeSession progress=c.edit(cell,solution[cell]).session;
                same(progress,controller(wire,backend).reload().session);same(initial,c.undo().session);
                for(int i=0;i<count;i++)if(givens[i]==null)c.edit(i,solution[i]);
                check(c.snapshot().session.board.solved&&c.snapshot().session.board.conflicts().length==0,"Real terminal solve missing");
                same(c.snapshot().session,controller(wire,backend).reload().session);same(initial,c.restart(true).session);
                for(int i=0;i<others.length;i++){
                    check(Arrays.equals(bytes[i],previous[i].read()),"Another practice file changed");
                    final int other=i;reject(()->NumericPracticeRecord.decode(others[other],backend.read()),"Misrouted Jigsaw record");
                }
                String req="{\"schemaVersion\":2,\"family\":\"jigsawSudoku\",\"recipeVersion\":2,\"operation\":\"generate\",\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\"}";
                String raw=new String(PuzzleMechanicsNative.handlePracticeV2(req.getBytes(StandardCharsets.UTF_8)),StandardCharsets.UTF_8);
                org.json.JSONObject malformed=new org.json.JSONObject(raw);
                org.json.JSONArray map=malformed.getJSONObject("numeric").getJSONArray("regions");
                for(int i=0;i<count;i++)map.put(i,(i/n+i%n)%n); // n cells per ID, but disconnected.
                NumericPracticeWire fake=new NumericPracticeWire(F,input->malformed.toString().getBytes(StandardCharsets.UTF_8));
                reject(()->fake.generate(band,seed),"Disconnected region admitted");
                System.out.println("Jigsaw Sudoku "+band+" "+n+"x"+n+" accepted="+initial.board.seed+": visible regions, solve, restart, replay and isolation passed");
            }
            check(regionOnly,"Missing actual region-only conflict witness");
            System.out.println("Jigsaw Sudoku 6/6 real board witnesses, host only.");
        }finally{try(var paths=Files.walk(root)){for(Path p:paths.sorted(java.util.Comparator.reverseOrder()).toList())Files.deleteIfExists(p);}}
    }
}
