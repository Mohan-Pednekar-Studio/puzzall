package com.mohanpednekar.puzzall;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.*;
import org.json.*;

/** Local input journal. No answers, geometry or cached solved flag persisted.
 * Undo/restart are replayed from the accepted seed. */
final class SpatialPracticeStore {
    static final int MAX_BYTES=32768,MAX_ACTIONS=2048;
    private static final Object LOCK=new Object();
    static final class Game {
        final SpatialPracticeBoard board;
        private final Integer[] entries;
        private final int[] edges;
        private final List<int[]> actions;
        private Game(SpatialPracticeBoard board,Integer[] entries,int[] edges,List<int[]> actions){
            this.board=board;this.entries=entries.clone();this.edges=edges.clone();this.actions=copy(actions);
        }
        private static List<int[]> copy(List<int[]> xs){List<int[]> a=new ArrayList<>();for(int[] x:xs)a.add(x.clone());return Collections.unmodifiableList(a);}
        int moves(){return actions.size();}
        Integer value(int i){return entries[i];}
        boolean edge(int a,int b){return edgeAt(a,b)>=0;}
        private int edgeAt(int a,int b){int x=Math.min(a,b),y=Math.max(a,b);for(int i=0;i<edges.length;i+=2)if(edges[i]==x&&edges[i+1]==y)return i;return -1;}
        static Game generate(SpatialPracticeWire wire,String band,String root)throws Exception{
            SpatialPracticeBoard b=new SpatialPracticeBoard(wire.family,wire.call(band,root,null,null,true));
            return new Game(b,b.givens(),new int[0],Collections.emptyList());
        }
        static Game initial(SpatialPracticeWire wire,String band,String accepted)throws Exception{
            SpatialPracticeBoard generated=new SpatialPracticeBoard(wire.family,wire.call(band,accepted,null,null,true));
            if(!accepted.equals(generated.seed))throw new IllegalArgumentException("Accepted seed no longer available");
            SpatialPracticeBoard b=new SpatialPracticeBoard(wire.family,wire.call(band,accepted,
                    wire.family==SpatialPracticeWire.Family.MAZE?null:generated.givens(),
                    wire.family==SpatialPracticeWire.Family.MAZE?new int[0]:null,false));
            generated.samePuzzle(b);
            return new Game(b,b.givens(),new int[0],Collections.emptyList());
        }
        int[] anchors(SpatialPracticeWire wire,int piece,int orientation)throws Exception{
            if(board.family!=SpatialPracticeWire.Family.SHAPE||board.solved)return new int[0];
            SpatialPracticeBoard b=new SpatialPracticeBoard(wire.family,wire.call(board.band,board.seed,entries,new int[]{piece,orientation,-1},false));
            board.samePuzzle(b);if(b.edited()!=null||b.anchors()==null||b.solved!=board.solved)throw new IllegalStateException("Invalid anchor response");
            return b.anchors();
        }
        Game apply(SpatialPracticeWire wire,int[] action)throws Exception{
            if(board.solved||actions.size()>=MAX_ACTIONS||wire.family!=board.family)throw new IllegalArgumentException("Action unavailable");
            Integer[] next=entries;int[] route=edges;
            SpatialPracticeBoard b;
            if(board.family==SpatialPracticeWire.Family.MAZE){
                if(action.length!=2||action[0]<0||action[1]<0||action[0]>=board.size*board.size||action[1]>=board.size*board.size||action[0]==action[1])throw new IllegalArgumentException("Invalid edge");
                int old=edgeAt(action[0],action[1]);
                if(old<0){route=Arrays.copyOf(edges,edges.length+2);route[edges.length]=Math.min(action[0],action[1]);route[edges.length+1]=Math.max(action[0],action[1]);}
                else{route=new int[edges.length-2];System.arraycopy(edges,0,route,0,old);System.arraycopy(edges,old+2,route,old,edges.length-old-2);}
                b=new SpatialPracticeBoard(wire.family,wire.call(board.band,board.seed,null,route,false));
            }else{
                if(action.length!=(board.family==SpatialPracticeWire.Family.MAP?2:3))throw new IllegalArgumentException("Invalid edit");
                b=new SpatialPracticeBoard(wire.family,wire.call(board.band,board.seed,entries,action,false));
                next=b.edited();if(next==null||Arrays.equals(next,entries))throw new IllegalArgumentException("No edit accepted");
            }
            board.samePuzzle(b);
            List<int[]> history=new ArrayList<>(actions);history.add(action.clone());
            return new Game(b,next,route,history);
        }
        Game restart(SpatialPracticeWire wire)throws Exception{Game g=initial(wire,board.band,board.seed);board.samePuzzle(g.board);return g;}
        Game undo(SpatialPracticeWire wire)throws Exception{
            if(actions.isEmpty()||board.solved)throw new IllegalArgumentException("Nothing to undo");
            Game g=restart(wire);for(int i=0;i<actions.size()-1;i++)g=g.apply(wire,actions.get(i));return g;
        }
        byte[] record()throws Exception{
            JSONArray a=new JSONArray();for(int[] x:actions)a.put(SpatialPracticeWire.vector(x));
            return new JSONObject().put("version",1).put("family",board.family.id).put("recipe",2).put("band",board.band).put("seed",board.seed).put("actions",a).toString().getBytes(StandardCharsets.UTF_8);
        }
        static Game restore(SpatialPracticeWire wire,byte[] bytes)throws Exception{
            if(bytes==null||bytes.length>MAX_BYTES)throw new IllegalArgumentException("Invalid record length");
            JSONObject r=MovePracticeWire.object(bytes);
            MovePracticeWire.fields(r,new String[]{"version","family","recipe","band","seed","actions"});
            MovePracticeWire.integer(r.get("version"),1,1);MovePracticeWire.integer(r.get("recipe"),2,2);
            if(!wire.family.id.equals(r.get("family")))throw new IllegalArgumentException("Wrong record");
            Game g=initial(wire,MovePracticeWire.string(r.get("band")),MovePracticeWire.string(r.get("seed")));
            JSONArray a=r.getJSONArray("actions");if(a.length()>MAX_ACTIONS)throw new IllegalArgumentException("Oversized history");
            for(int i=0;i<a.length();i++)g=g.apply(wire,SpatialPracticeBoard.ints(a.getJSONArray(i),-1,255,3,false));
            return g;
        }
    }
    static final class Observation{
        final Game game;private final byte[] bytes;private final SpatialPracticeStore owner;private boolean spent;
        Observation(SpatialPracticeStore owner,byte[] bytes,Game game){this.owner=owner;this.bytes=bytes==null?null:bytes.clone();this.game=game;}
    }
    private final SpatialPracticeWire wire;
    private final NumericPracticeStore.Backend backend;
    SpatialPracticeStore(SpatialPracticeWire wire,NumericPracticeStore.Backend backend){this.wire=wire;this.backend=backend;}
    Observation load()throws Exception{
        synchronized(LOCK){byte[] data=backend.read();return new Observation(this,data,data==null?null:Game.restore(wire,data));}
    }
    Observation commit(Observation expected,Game game,boolean replacing)throws Exception{
        synchronized(LOCK){
            if(expected==null||expected.owner!=this||expected.spent||!Arrays.equals(expected.bytes,backend.read()))throw new IOException("Saved puzzle changed; reload");
            if(game==null||game.board.family!=wire.family)throw new IllegalArgumentException("Wrong local puzzle");
            if(replacing){if(game.moves()!=0)throw new IllegalArgumentException("New puzzle must start empty");}
            else {if(expected.game==null)throw new IllegalArgumentException("Missing puzzle");expected.game.board.samePuzzle(game.board);}
            byte[] data=game.record();if(data.length>MAX_BYTES)throw new IOException("Record too large");
            // The immutable Game can only be created by actual accepted engine calls.
            expected.spent=true;backend.write(data);
            if(!Arrays.equals(data,backend.read()))throw new IOException("Commit not confirmed; reload");
            return new Observation(this,data,game);
        }
    }
}
