package com.mohanpednekar.puzzall;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.charset.StandardCharsets;
import java.util.*;
import org.json.*;

/** Shared input-only spatial contract. Map and piece decisions are atomic
 * engine commands, not independently implemented Java geometry rules.
 * Maze edits submit literal edge input for the engine to validate. */
final class SpatialPracticeWire {
    enum Family {
        MAP("mapColouring","regionColouring","entries","Map Colouring"),
        SHAPE("shapeFit","shapePlacement","entries","Shape Fit"),
        MAZE("maze","mazePath","inputs","Maze");
        final String id,renderer,input,title;
        Family(String id,String renderer,String input,String title){this.id=id;this.renderer=renderer;this.input=input;this.title=title;}
    }
    final Family family;
    SpatialPracticeWire(Family f){family=Objects.requireNonNull(f);}
    private static final class Linked {
        static final Map<Family,List<String>> bands=read();
        static Map<Family,List<String>> read(){
            try{
                JSONObject root=MovePracticeWire.object(PuzzleMechanicsNative.readPracticeCapabilitiesV1());
                MovePracticeWire.integer(root.get("schemaVersion"),1,1);
                JSONArray all=root.getJSONArray("families");
                Map<Family,List<String>> result=new EnumMap<>(Family.class);
                for(int i=0;i<all.length();i++){
                    JSONObject cap=all.getJSONObject(i);
                    Family family=null;
                    for(Family f:Family.values())if(f.id.equals(cap.get("id"))){family=f;break;}
                    if(family==null)continue;
                    if(!PuzzleProductCatalogue.isReleased(family.id)||!family.renderer.equals(cap.get("renderer")))throw new IllegalArgumentException("Wrong spatial catalogue");
                    Set<String> qualified=new HashSet<>();
                    JSONArray qb=cap.getJSONArray("qualifiedBands");for(int j=0;j<qb.length();j++)qualified.add(MovePracticeWire.string(qb.get(j)));
                    JSONArray routes=cap.getJSONArray("routes");
                    for(int j=0;j<routes.length();j++){
                        JSONObject route=routes.getJSONObject(j);
                        if(!Integer.valueOf(2).equals(route.get("schemaVersion"))||!Integer.valueOf(2).equals(route.get("recipeVersion"))||!family.input.equals(route.get("input")))continue;
                        if(!family.id.equals(route.get("family")))throw new IllegalArgumentException("Wrong spatial route");
                        Set<String> found=new HashSet<>();JSONArray rb=route.getJSONArray("bands");
                        for(int k=0;k<rb.length();k++)if(!found.add(MovePracticeWire.string(rb.get(k))))throw new IllegalArgumentException("Duplicate spatial band");
                        if(!found.equals(qualified)||!MovePracticeWire.LEVELS.containsAll(found))throw new IllegalArgumentException("Incomplete spatial coverage");
                        List<String> ordered=new ArrayList<>();for(String band:MovePracticeWire.LEVELS)if(found.contains(band))ordered.add(band);
                        if(result.put(family,Collections.unmodifiableList(ordered))!=null)throw new IllegalArgumentException("Duplicate spatial route");
                    }
                }
                if(result.size()!=Family.values().length)throw new IllegalArgumentException("Missing spatial route");
                return Collections.unmodifiableMap(result);
            }catch(Exception|LinkageError e){return Collections.emptyMap();}
        }
    }
    static List<String> bands(Family f){return Linked.bands.getOrDefault(f,Collections.emptyList());}
    static JSONArray vector(Integer[] a)throws JSONException{
        JSONArray j=new JSONArray();for(Integer x:a)j.put(x==null?JSONObject.NULL:x);return j;
    }
    static JSONArray vector(int[] a){JSONArray j=new JSONArray();for(int x:a)j.put(x);return j;}
    /** Returns the engine's bounded, typed field container; no solution field admitted.
     * Further renderer-specific geometry validation occurs before a view is built. */
    JSONObject call(String band,String seed,Integer[] entries,int[] command,boolean generate)throws Exception{
        if(!bands(family).contains(band))throw new IllegalArgumentException("Spatial band unavailable");
        NumericPracticeWire.requireSeed(seed);
        JSONObject q=new JSONObject().put("schemaVersion",2).put("recipeVersion",2).put("family",family.id)
            .put("difficulty",band).put("seed",seed).put("operation",generate?"generate":"evaluate");
        if(entries!=null)q.put("entries",vector(entries));if(command!=null)q.put("inputs",vector(command));
        byte[] data=q.toString().getBytes(StandardCharsets.UTF_8);
        if(data.length>4096)throw new IllegalArgumentException("Oversized spatial input");
        JSONObject r=MovePracticeWire.object(PuzzleMechanicsNative.handlePracticeV2(data));
        if(r.has("error"))throw new IllegalStateException("Shared spatial engine refused request");
        MovePracticeWire.fields(r,new String[]{"schemaVersion","recipeVersion","family","difficulty","seed","spatial"});
        if(!Integer.valueOf(2).equals(r.get("schemaVersion"))||!Integer.valueOf(2).equals(r.get("recipeVersion"))||
            !family.id.equals(r.get("family"))||!band.equals(r.get("difficulty")))throw new IllegalArgumentException("Spatial identity mismatch");
        String accepted=MovePracticeWire.string(r.get("seed"));NumericPracticeWire.requireSeed(accepted);
        if(!generate&&!seed.equals(accepted))throw new IllegalArgumentException("Accepted seed shifted");
        JSONObject p=r.getJSONObject("spatial");
        MovePracticeWire.fields(p,new String[]{"size","symbols","givens","solved"},"layout","pieces","openings","conflicts","completedPieces","editedEntries","legalAnchors","pieceOrientations");
        int size=MovePracticeWire.integer(p.get("size"),5,16);
        if(p.getJSONArray("givens").length()!=size*size)throw new IllegalArgumentException("Spatial board size");
        return r;
    }
}
