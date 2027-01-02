package com.mohanpednekar.puzzall;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.ByteBuffer;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.*;
import org.json.*;

/** One native move contract. Legal moves, resulting pieces and win/stuck outcomes
 * are all supplied by the pinned shared engine; this consumer never simulates rules. */
final class MovePracticeWire {
    enum Family {
        PEG("pegSolitaire","pegJumps","Peg Solitaire"),
        SOW("sowing","seedSowing","Sowing"),
        STOREHOUSE("storehouseSowing","seedSowing","Storehouse Sowing"),
        HANOI("towerOfHanoi","stackTransfer","Tower of Hanoi"),
        JUGS("waterJugs","jugPour","Water Jugs"),
        SLIDING("slidingTiles","slidingGrid","Sliding Tiles");
        final String wire,renderer,title;
        Family(String wire,String renderer,String title){this.wire=wire;this.renderer=renderer;this.title=title;}
    }
    static final List<String> LEVELS=Collections.unmodifiableList(Arrays.asList("beginner","easy","medium","hard","expert"));
    static final int MAX_MOVES=160;
    interface NativeCall { byte[] handle(byte[] input); }
    private final Family family;
    private final NativeCall nativeCall;
    MovePracticeWire(Family family){this(family,PuzzleMechanicsNative::handlePracticeV2,false);}
    MovePracticeWire(Family family,boolean internalPreview){this(family,PuzzleMechanicsNative::handlePracticeV2,internalPreview);}
    MovePracticeWire(Family family,NativeCall call){this(family,call,false);}
    private MovePracticeWire(Family family,NativeCall call,boolean internalPreview){
        this.family=Objects.requireNonNull(family);nativeCall=Objects.requireNonNull(call);
        if(!PuzzleProductCatalogue.isAdmitted(family.wire,internalPreview))throw new IllegalArgumentException("Internal practice preview only");
    }

    static final class Move {
        final int from,to;
        Move(int from,int to){if(from<0||from>=64||to<0||to>=64)throw new IllegalArgumentException("Invalid point");this.from=from;this.to=to;}
        @Override public boolean equals(Object o){return o instanceof Move && ((Move)o).from==from && ((Move)o).to==to;}
        @Override public int hashCode(){return 64*from+to;}
        JSONObject json()throws JSONException{return new JSONObject().put("from",from).put("to",to);}
    }
    static final class Board {
        final Family family;final String band,seed;final int size,movesMade;final Integer target,moveLimit;
        final boolean solved,stuck;
        private final int[] layout,path,goalAmounts;
        private final Integer[] entries;
        final List<Move> legal;
        Board(Family family,String band,String seed,int size,int[] layout,Integer[] entries,int[] path,Integer target,int[] goals,List<Move> legal,int made,Integer limit,boolean solved,boolean stuck){
            this.family=family;this.band=band;this.seed=seed;this.size=size;this.layout=layout.clone();this.entries=entries.clone();
            this.path=path==null?null:path.clone();this.target=target;this.goalAmounts=goals==null?null:goals.clone();
            this.legal=Collections.unmodifiableList(new ArrayList<>(legal));movesMade=made;moveLimit=limit;this.solved=solved;this.stuck=stuck;
        }
        int[] layout(){return layout.clone();}
        Integer[] entries(){return entries.clone();}
        int[] path(){return path==null?null:path.clone();}
        int[] goals(){return goalAmounts==null?null:goalAmounts.clone();}
        int value(int i){return entries[i]==null?0:entries[i];}
        void samePuzzle(Board b){
            if(b==null||family!=b.family||!band.equals(b.band)||!seed.equals(b.seed)||size!=b.size||
                !Arrays.equals(layout,b.layout)||!Arrays.equals(path,b.path)||!Arrays.equals(goalAmounts,b.goalAmounts)||
                !Objects.equals(target,b.target)||!Objects.equals(moveLimit,b.moveLimit))throw new IllegalStateException("Move replay changed puzzle identity");
        }
    }
    private static class Linked {
        static final Map<Family,List<String>> BANDS=load();
        private static Map<Family,List<String>> load(){
            try{return capabilities(PuzzleMechanicsNative.readPracticeCapabilitiesV1(),true);}catch(Exception|LinkageError e){return Collections.emptyMap();}
        }
    }
    static List<String> bands(Family family){return Linked.BANDS.getOrDefault(family,Collections.emptyList());}
    static void requireAvailable(){if(Linked.BANDS.size()!=Family.values().length)throw new IllegalStateException("Move catalogue unavailable");}
    static Map<Family,List<String>> capabilities(byte[] bytes)throws Exception{return capabilities(bytes,false);}
    static Map<Family,List<String>> capabilities(byte[] bytes,boolean internalPreview)throws Exception{
        JSONObject root=object(bytes);
        if(integer(root.get("schemaVersion"),1,1)!=1)throw new IllegalArgumentException("Unknown catalogue");
        JSONArray families=root.getJSONArray("families");
        if(families.length()>100)throw new IllegalArgumentException("Catalogue too large");
        Map<Family,List<String>> result=new EnumMap<>(Family.class);
        Set<String> seen=new HashSet<>();
        for(int i=0;i<families.length();i++){
            JSONObject f=families.getJSONObject(i);
            String id=string(f.get("id"));if(!seen.add(id))throw new IllegalArgumentException("Duplicate catalogue family");
            Family family=null;for(Family x:Family.values())if(x.wire.equals(id)){family=x;break;}
            if(family==null)continue;
            if(!PuzzleProductCatalogue.isAdmitted(id,internalPreview))continue;
            if(!family.renderer.equals(f.get("renderer")))throw new IllegalArgumentException("Wrong product renderer");
            List<String> qualified=bandList(f.getJSONArray("qualifiedBands"));
            JSONArray routes=f.getJSONArray("routes");
            if(routes.length()>16)throw new IllegalArgumentException("Too many routes");
            for(int j=0;j<routes.length();j++){
                JSONObject r=routes.getJSONObject(j);
                if(!Integer.valueOf(2).equals(r.get("schemaVersion"))||!Integer.valueOf(2).equals(r.get("recipeVersion"))||!"moves".equals(r.get("input")))continue;
                if(!family.wire.equals(r.get("family")))throw new IllegalArgumentException("Wrong move family");
                List<String> available=bandList(r.getJSONArray("bands"));
                if(!new HashSet<>(qualified).equals(new HashSet<>(available))||result.put(family,Collections.unmodifiableList(available))!=null)throw new IllegalArgumentException("Incomplete or duplicate move route");
            }
        }
        if(result.size()!=Family.values().length-(internalPreview?0:1))throw new IllegalArgumentException("Missing move route");
        return Collections.unmodifiableMap(result);
    }
    private static List<String> bandList(JSONArray a)throws Exception{
        Set<String> s=new HashSet<>();for(int i=0;i<a.length();i++){String b=string(a.get(i));if(!LEVELS.contains(b)||!s.add(b))throw new IllegalArgumentException("Invalid band");}
        List<String> result=new ArrayList<>();for(String b:LEVELS)if(s.contains(b))result.add(b);if(result.isEmpty())throw new IllegalArgumentException("Empty bands");return result;
    }
    static JSONObject object(byte[] bytes)throws Exception{
        if(bytes==null||bytes.length==0||bytes.length>65536)throw new IllegalArgumentException("Invalid response size");
        String raw=StandardCharsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT).onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(bytes)).toString();
        StrictJson.requireObject(raw);return new JSONObject(raw);
    }
    static String string(Object value){if(!(value instanceof String))throw new IllegalArgumentException("Expected string");return (String)value;}
    static int integer(Object value,int min,int max){if(!(value instanceof Integer)||((int)value)<min||((int)value)>max)throw new IllegalArgumentException("Invalid integer");return (int)value;}
    private static boolean bool(Object v){if(!(v instanceof Boolean))throw new IllegalArgumentException("Invalid boolean");return (boolean)v;}
    static void fields(JSONObject p,String[] required,String... optional)throws Exception{
        Set<String> allowed=new HashSet<>(Arrays.asList(required));allowed.addAll(Arrays.asList(optional));
        for(Iterator<String> i=p.keys();i.hasNext();)if(!allowed.contains(i.next()))throw new IllegalArgumentException("Unexpected response field");
        for(String key:required)if(!p.has(key))throw new IllegalArgumentException("Missing response field");
    }
    private static int[] ints(JSONArray a,int max,int lo,int hi)throws Exception{
        if(a.length()>max)throw new IllegalArgumentException("Oversized vector");
        int[] v=new int[a.length()];for(int i=0;i<v.length;i++)v[i]=integer(a.get(i),lo,hi);return v;
    }
    static List<Move> moves(JSONArray array,int max)throws Exception{
        if(array.length()>max)throw new IllegalArgumentException("Too many moves");
        List<Move> result=new ArrayList<>();
        for(int i=0;i<array.length();i++){JSONObject x=array.getJSONObject(i);fields(x,new String[]{"from","to"});result.add(new Move(integer(x.get("from"),0,63),integer(x.get("to"),0,63)));}
        return result;
    }
    Board generate(String band,String root)throws Exception{return request(band,root,null);}
    Board evaluate(String band,String seed,List<Move> moves)throws Exception{if(moves==null||moves.size()>MAX_MOVES)throw new IllegalArgumentException("Invalid history");return request(band,seed,moves);}
    private Board request(String band,String seed,List<Move> history)throws Exception{
        requireAvailable();if(!bands(family).contains(band))throw new IllegalArgumentException("Unsupported level");
        NumericPracticeWire.requireSeed(seed);
        JSONObject q=new JSONObject().put("schemaVersion",2).put("family",family.wire).put("recipeVersion",2).put("operation",history==null?"generate":"evaluate").put("difficulty",band).put("seed",seed);
        if(history!=null){JSONArray a=new JSONArray();for(Move m:history)a.put(m.json());q.put("moves",a);}
        byte[] data=q.toString().getBytes(StandardCharsets.UTF_8);
        if(data.length>4096)throw new IllegalArgumentException("Oversized move request");
        JSONObject r=object(nativeCall.handle(data));
        if(r.has("error"))throw new IllegalStateException("Shared engine refused move or board");
        fields(r,new String[]{"schemaVersion","family","recipeVersion","difficulty","seed","moveBoard"});
        if(integer(r.get("schemaVersion"),2,2)!=2||integer(r.get("recipeVersion"),2,2)!=2||!family.wire.equals(r.get("family"))||!band.equals(r.get("difficulty")))throw new IllegalArgumentException("Wrong move route");
        String accepted=string(r.get("seed"));NumericPracticeWire.requireSeed(accepted);
        if(history!=null&&!seed.equals(accepted))throw new IllegalArgumentException("Replay shifted accepted seed");
        JSONObject p=r.getJSONObject("moveBoard");
        fields(p,new String[]{"size","layout","entries","legal","movesMade","solved","stuck"},"path","target","goalAmounts","moveLimit");
        int size=integer(p.get("size"),3,8),cells=size*size;
        int[] layout=ints(p.getJSONArray("layout"),cells,-1,10000);
        JSONArray a=p.getJSONArray("entries");if(a.length()!=cells||layout.length!=cells)throw new IllegalArgumentException("Wrong board size");
        Integer[] entries=new Integer[cells];for(int i=0;i<cells;i++){Object v=a.get(i);entries[i]=v==JSONObject.NULL?null:integer(v,0,10000);}
        int[] path=p.has("path")?ints(p.getJSONArray("path"),cells,0,cells-1):null;
        if(path!=null&&(path.length==0||Arrays.stream(path).distinct().count()!=path.length))throw new IllegalArgumentException("Invalid path");
        Integer target=p.has("target")?integer(p.get("target"),0,cells-1):null;
        int[] goals=p.has("goalAmounts")?ints(p.getJSONArray("goalAmounts"),3,0,10000):null;
        Integer limit=p.has("moveLimit")?integer(p.get("moveLimit"),1,MAX_MOVES):null;
        int made=integer(p.get("movesMade"),0,MAX_MOVES);
        boolean solved=bool(p.get("solved")),stuck=bool(p.get("stuck"));
        List<Move> legal=moves(p.getJSONArray("legal"),4096);
        int points=family==Family.HANOI||family==Family.JUGS?3:cells;
        for(Move m:legal)if(m.from>=points||m.to>=points)throw new IllegalArgumentException("Move outside board");
        if(made!=(history==null?0:history.size())||(limit!=null&&made>limit)||new HashSet<>(legal).size()!=legal.size()||
           (solved&&(!legal.isEmpty()||stuck))||stuck!=(!solved&&legal.isEmpty()))throw new IllegalArgumentException("Inconsistent move outcome");
        if(family==Family.JUGS){if(goals==null||goals.length!=3||target!=null)throw new IllegalArgumentException("Wrong jug geometry");
            for(int i=0;i<3;i++)if(layout[i]<=0||entries[i]==null||entries[i]>layout[i]||goals[i]>layout[i])throw new IllegalArgumentException("Invalid jug amount");
        }else if(family==Family.SLIDING){
            if(size!=3||goals!=null||target!=null||path!=null||Arrays.stream(layout).distinct().count()!=9||
                Arrays.stream(layout).anyMatch(v->v<0||v>8)||Arrays.stream(entries).anyMatch(v->v==null||v<0||v>8)||
                Arrays.stream(entries).distinct().count()!=9)throw new IllegalArgumentException("Invalid sliding geometry");
        }else if(goals!=null||target==null)throw new IllegalArgumentException("Missing goal");
        if(family==Family.HANOI&&(target>=3||Arrays.stream(entries).limit(size).anyMatch(v->v==null||v>2)))throw new IllegalArgumentException("Wrong tower geometry");
        if((family==Family.SOW||family==Family.STOREHOUSE)!=(path!=null))throw new IllegalArgumentException("Missing board path");
        return new Board(family,band,accepted,size,layout,entries,path,target,goals,legal,made,limit,solved,stuck);
    }
}
