package com.mohanpednekar.puzzall;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.*;
import org.json.*;

/** Input-only immutable moves and exact local persistence. No mutable native
 * pointer is saved; each restore/undo replays the accepted seed in PuzzleCore. */
final class MovePracticeStore {
    private static final Object LOCK=new Object();
    static final int MAX_BYTES=8192;
    static final class Game {
        final MovePracticeWire.Board board;
        final List<MovePracticeWire.Move> history;
        Game(MovePracticeWire.Board board,List<MovePracticeWire.Move> moves){
            this.board=Objects.requireNonNull(board);history=Collections.unmodifiableList(new ArrayList<>(moves));
            if(board.movesMade!=history.size())throw new IllegalArgumentException("Wrong history length");
        }
        static Game generate(MovePracticeWire wire,String band,String root)throws Exception{return new Game(wire.generate(band,root),Collections.emptyList());}
        Game play(MovePracticeWire wire,MovePracticeWire.Move move)throws Exception{
            if(board.solved||board.stuck||!board.legal.contains(move))throw new IllegalArgumentException("Not a legal move");
            List<MovePracticeWire.Move> next=new ArrayList<>(history);next.add(move);return replay(wire,next);
        }
        Game undo(MovePracticeWire wire)throws Exception{
            if(board.solved||history.isEmpty())throw new IllegalArgumentException("Nothing to undo");
            return replay(wire,new ArrayList<>(history.subList(0,history.size()-1)));
        }
        Game restart(MovePracticeWire wire)throws Exception{return replay(wire,Collections.emptyList());}
        private Game replay(MovePracticeWire wire,List<MovePracticeWire.Move> next)throws Exception{
            MovePracticeWire.Board b=wire.evaluate(board.band,board.seed,next);board.samePuzzle(b);return new Game(b,next);
        }
        byte[] record()throws JSONException{
            JSONArray a=new JSONArray();for(MovePracticeWire.Move m:history)a.put(m.json());
            return new JSONObject().put("version",1).put("family",board.family.wire).put("recipe",2).put("band",board.band).put("seed",board.seed).put("moves",a).toString().getBytes(StandardCharsets.UTF_8);
        }
        static Game restore(MovePracticeWire wire,MovePracticeWire.Family family,byte[] bytes)throws Exception{
            if(bytes==null||bytes.length>MAX_BYTES)throw new IllegalArgumentException("Invalid record length");
            JSONObject r=MovePracticeWire.object(bytes);
            MovePracticeWire.fields(r,new String[]{"version","family","recipe","band","seed","moves"});
            if(MovePracticeWire.integer(r.get("version"),1,1)!=1||MovePracticeWire.integer(r.get("recipe"),2,2)!=2||!family.wire.equals(r.get("family")))throw new IllegalArgumentException("Wrong record identity");
            List<MovePracticeWire.Move> history=MovePracticeWire.moves(r.getJSONArray("moves"),MovePracticeWire.MAX_MOVES);
            return new Game(wire.evaluate(MovePracticeWire.string(r.get("band")),MovePracticeWire.string(r.get("seed")),history),history);
        }
    }
    static final class Observation {
        final Game game;
        private final byte[] bytes;
        private final MovePracticeStore owner;
        private boolean spent;
        Observation(MovePracticeStore owner,byte[] bytes,Game game){this.owner=owner;this.bytes=bytes==null?null:bytes.clone();this.game=game;}
    }
    private final MovePracticeWire wire;
    private final MovePracticeWire.Family family;
    private final NumericPracticeStore.Backend backend;
    MovePracticeStore(MovePracticeWire.Family family,MovePracticeWire wire,NumericPracticeStore.Backend backend){this.wire=wire;this.family=family;this.backend=backend;}
    Observation load()throws Exception{
        synchronized(LOCK){
            byte[] bytes=backend.read();
            return new Observation(this,bytes,bytes==null?null:Game.restore(wire,family,bytes));
        }
    }
    Observation commit(Observation expected,Game candidate,boolean replacing)throws Exception{
        synchronized(LOCK){
            if(expected==null||expected.owner!=this||expected.spent||!Arrays.equals(expected.bytes,backend.read()))throw new IOException("Saved move puzzle changed; reload it");
            if(candidate==null||candidate.board.family!=family)throw new IllegalArgumentException("Wrong local puzzle");
            if(replacing){if(!candidate.history.isEmpty())throw new IllegalArgumentException("A new puzzle must start empty");}
            else {if(expected.game==null)throw new IllegalArgumentException("No saved puzzle");expected.game.board.samePuzzle(candidate.board);}
            byte[] bytes=candidate.record();
            if(bytes.length>MAX_BYTES)throw new IOException("Oversized move record");
            // Replay before mutation and verify the exact saved bytes after it.
            Game restored=Game.restore(wire,family,bytes);candidate.board.samePuzzle(restored.board);
            if(!Arrays.equals(candidate.board.entries(),restored.board.entries())||candidate.board.solved!=restored.board.solved||candidate.board.stuck!=restored.board.stuck)throw new IOException("Move candidate does not replay");
            expected.spent=true;
            backend.write(bytes);
            if(!Arrays.equals(bytes,backend.read()))throw new IOException("Move commit could not be confirmed; reload it");
            return new Observation(this,bytes,restored);
        }
    }
}
