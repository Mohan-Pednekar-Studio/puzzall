package com.mohanpednekar.puzzall;
import java.util.*;
import java.io.IOException;

/** Real pinned C/JNI engine, not a fake move implementation. */
public final class MovePracticeHostSmoke {
    static void check(boolean ok,String m){if(!ok)throw new AssertionError(m);}
    interface Throwing{void run()throws Exception;}
    static void reject(Throwing work)throws Exception{try{work.run();}catch(Exception expected){return;}throw new AssertionError("Expected rejection");}
    static final class Memory implements NumericPracticeStore.Backend {
        byte[] saved;int writes;
        @Override public byte[] read(){return saved==null?null:saved.clone();}
        @Override public void write(byte[] data){saved=data.clone();writes++;}
    }
    public static void main(String[] args)throws Exception{
        int count=0;
        for(MovePracticeWire.Family family:MovePracticeWire.Family.values()){
            if(!PuzzleProductCatalogue.isReleased(family.wire))continue;
            MovePracticeWire wire=new MovePracticeWire(family);
            for(String band:MovePracticeWire.bands(family)){
                MovePracticeStore.Game initial=MovePracticeStore.Game.generate(wire,band,"12648430");
                check(!initial.board.solved&&!initial.board.legal.isEmpty(),"actual unsolved board");
                MovePracticeStore.Game restored=MovePracticeStore.Game.restore(wire,family,initial.record());
                check(Arrays.equals(initial.board.entries(),restored.board.entries()),"exact accepted replay");
                MovePracticeWire.Move move=initial.board.legal.get(0);
                MovePracticeStore.Game next=initial.play(wire,move);
                check(next.history.size()==1 && !Arrays.equals(next.board.entries(),initial.board.entries()),"actual input-derived move");
                check(Arrays.equals(MovePracticeStore.Game.restore(wire,family,next.record()).board.entries(),next.board.entries()),"durable move record replay");
                if(!next.board.solved)check(Arrays.equals(next.undo(wire).board.entries(),initial.board.entries()),"actual undo replay");
                check(Arrays.equals(next.restart(wire).board.entries(),initial.board.entries()),"same accepted seed restart");
                reject(()->initial.play(wire,new MovePracticeWire.Move(63,63)));
                Memory memory=new Memory();MovePracticeStore store=new MovePracticeStore(family,wire,memory);
                MovePracticeStore.Observation absent=store.load(),created=store.commit(absent,initial,true);
                MovePracticeStore.Observation latest=store.commit(created,next,false);
                int writes=memory.writes;
                reject(()->store.commit(created,initial,false));
                check(memory.writes==writes&&Arrays.equals(store.load().game.board.entries(),next.board.entries()),"no stale overwrite");
                check(latest.game.board.solved==next.board.solved,"terminal parity");
                byte[] malformed="{\"version\":1}".getBytes(java.nio.charset.StandardCharsets.UTF_8);
                memory.saved=malformed;
                reject(store::load);check(memory.writes==writes&&Arrays.equals(memory.saved,malformed),"corruption preserved read-only");
                System.out.println(family.wire+" "+band+" accepted="+initial.board.seed+" actual move/reopen/restart passed.");count++;
            }
        }
        check(count==11,"all five released move families and 11 qualified bands");
        System.out.println("Move practice actual JNI 11/11; input-only durable replay, CAS, undo/restart, corruption fence passed.");
    }
}
