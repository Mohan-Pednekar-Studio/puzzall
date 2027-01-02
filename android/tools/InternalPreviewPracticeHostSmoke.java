package com.mohanpednekar.puzzall;
import java.util.*;
import java.io.IOException;

/** Both qualified internal previews through the actual linked engine. */
public final class InternalPreviewPracticeHostSmoke {
    interface Throwing{void run()throws Exception;}
    static void reject(Throwing work)throws Exception{try{work.run();}catch(Exception expected){return;}throw new AssertionError("Expected rejection");}
    static void require(boolean x,String m){if(!x)throw new AssertionError(m);}
    static class Memory implements NumericPracticeStore.Backend{
        byte[] saved;int writes;
        public byte[] read(){return saved==null?null:saved.clone();}
        public void write(byte[] data){saved=data.clone();writes++;}
    }
    public static void main(String[] args)throws Exception{
        reject(()->new NumericPracticeWire(NumericPracticeFamily.MINE));
        reject(()->new MovePracticeWire(MovePracticeWire.Family.SLIDING));
        int n=0;
        NumericPracticeWire mine=new NumericPracticeWire(NumericPracticeFamily.MINE,true);
        for(String band:MovePracticeWire.LEVELS)if(NumericPracticeFamily.MINE.supports(band)){
            NumericPracticeWire.Board b=mine.generate(band,"12648430");
            Integer[] start=b.givens(),input=start.clone();int cell=-1;
            int[] clue=b.markLayout();
            for(int i=0;i<input.length;i++){require((clue[i]==-1)==(start[i]==null),"public clue/given");if(start[i]==null&&cell<0)cell=i;}
            require(cell>=0,"editable mine square");input[cell]=1;
            NumericPracticeWire.Board edit=mine.evaluate(band,b.seed,input);b.requireSamePuzzle(edit);
            require(mine.evaluate(band,b.seed,start).sameVisibleState(b),"accepted mine replay");
            require(mine.evaluate(band,b.seed,input).sameVisibleState(edit),"mine input replay");
            for(int i=0;i<input.length;i++)if(start[i]!=null){input[i]=1;break;}
            reject(()->mine.evaluate(band,b.seed,input));
            n++;System.out.println("Mine Logic "+band+" shared JNI given/edit/replay");
        }
        MovePracticeWire slide=new MovePracticeWire(MovePracticeWire.Family.SLIDING,true);
        for(String band:MovePracticeWire.bands(MovePracticeWire.Family.SLIDING)){
            MovePracticeStore.Game g=MovePracticeStore.Game.generate(slide,band,"12648430");
            MovePracticeWire.Move m=g.board.legal.get(0);
            MovePracticeStore.Game next=g.play(slide,m);
            require(!Arrays.equals(g.board.entries(),next.board.entries()),"tile did not move");
            if(!next.board.solved)require(Arrays.equals(g.board.entries(),next.undo(slide).board.entries()),"tile undo");
            Memory memory=new Memory();MovePracticeStore store=new MovePracticeStore(MovePracticeWire.Family.SLIDING,slide,memory);
            MovePracticeStore.Observation a=store.commit(store.load(),g,true);
            store.commit(a,next,false);
            require(Arrays.equals(store.load().game.board.entries(),next.board.entries()),"tile accepted replay");
            reject(()->store.commit(a,g,false));
            n++;System.out.println("Sliding Tiles "+band+" shared JNI edit/undo/CAS");
        }
        require(n==4,"Missing internal preview route");
    }
}
