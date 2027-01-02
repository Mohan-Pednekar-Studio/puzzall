package com.mohanpednekar.puzzall;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.ByteBuffer;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.*;
import org.json.*;

/** Read-only neutral engine catalogue. The local renderer registry chooses
 * only families it can display; mechanically qualified bands come from the
 * exact linked library, never a second handwritten difficulty catalogue. */
final class NumericPracticeCapabilities {
    private NumericPracticeCapabilities(){}
    private static final Set<String> VALID=Collections.unmodifiableSet(new HashSet<>(Arrays.asList("beginner","easy","medium","hard","expert")));
    private static class Linked {
        static final Map<String,Set<String>> BANDS=load();
        private static Map<String,Set<String>> load(){
            try { return parse(PuzzleMechanicsNative.readPracticeCapabilitiesV1(),true); }
            catch(Exception | LinkageError failed) { return Collections.emptyMap(); }
        }
    }
    static void requireAvailable(){
        if(Linked.BANDS.isEmpty())throw new IllegalStateException("Shared puzzle catalogue unavailable");
    }
    static boolean supports(NumericPracticeFamily family,String band){
        if(family==null||band==null)return false;
        return Linked.BANDS.getOrDefault(family.wireName,Collections.emptySet()).contains(band);
    }
    static Map<String,Set<String>> parse(byte[] bytes)throws Exception{return parse(bytes,false);}
    static Map<String,Set<String>> parse(byte[] bytes,boolean internalPreview)throws Exception{
        if(bytes==null||bytes.length==0||bytes.length>65536)throw new IllegalArgumentException("Invalid capability size");
        String raw=StandardCharsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT).onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(bytes)).toString();
        StrictJson.requireObject(raw);
        JSONObject root=new JSONObject(raw);
        if(!Integer.valueOf(1).equals(root.get("schemaVersion")))throw new IllegalArgumentException("Unknown capability schema");
        JSONArray families=root.getJSONArray("families");
        if(families.length()>100)throw new IllegalArgumentException("Too many capabilities");
        HashMap<String,Set<String>> result=new HashMap<>();
        HashSet<String> ids=new HashSet<>();
        for(int i=0;i<families.length();i++){
            JSONObject f=families.getJSONObject(i);
            String id=string(f.get("id"));
            if(!ids.add(id))throw new IllegalArgumentException("Duplicate capability family");
            Set<String> qualified=readBands(f.getJSONArray("qualifiedBands"));
            JSONArray routes=f.getJSONArray("routes");
            if(routes.length()>16)throw new IllegalArgumentException("Too many routes");
            for(int j=0;j<routes.length();j++){
                JSONObject r=routes.getJSONObject(j);
                if(!Integer.valueOf(2).equals(r.get("schemaVersion"))||!Integer.valueOf(2).equals(r.get("recipeVersion"))||!"entries".equals(r.get("input")))continue;
                String name=string(r.get("family"));
                // Metadata may include internal preview families; actual admission
                // is checked by the host and wire constructor. Only an
                // actually present numeric/mark-grid renderer may appear.
                if(!PuzzleProductCatalogue.isAdmitted(id,internalPreview))continue;
                NumericPracticeFamily renderer=null;
                for(NumericPracticeFamily k:NumericPracticeFamily.values())if(k.wireName.equals(name)){renderer=k;break;}
                if(renderer==null)continue;
                String expected=renderer==NumericPracticeFamily.BINARY?"takuzu":renderer==NumericPracticeFamily.DOTS?"kropki":renderer.wireName;
                if(!id.equals(expected)||!(renderer.usesZero()?"markGrid":"numberGrid").equals(f.get("renderer")))throw new IllegalArgumentException("Wrong renderer identity");
                Set<String> bands=readBands(r.getJSONArray("bands"));
                if(!qualified.containsAll(bands)||result.put(name,Collections.unmodifiableSet(bands))!=null)
                    throw new IllegalArgumentException("Invalid or duplicate route");
            }
        }
        if(result.size()!=NumericPracticeFamily.values().length-(internalPreview?0:1))
            throw new IllegalArgumentException("Missing rendered family capability");
        return Collections.unmodifiableMap(result);
    }
    private static String string(Object value){
        if(!(value instanceof String))throw new IllegalArgumentException("Expected capability string");
        return (String)value;
    }
    private static Set<String> readBands(JSONArray a)throws Exception{
        HashSet<String> bands=new HashSet<>();
        for(int i=0;i<a.length();i++){
            Object b=a.get(i);
            if(!(b instanceof String)||!VALID.contains(b)||!bands.add((String)b))
                throw new IllegalArgumentException("Unknown or repeated band");
        }
        return bands;
    }
}
