package com.mohanpednekar.puzzall;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.ByteBuffer;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.Objects;
import org.json.JSONArray;
import org.json.JSONObject;

/** Local Cage Math Check only. The engine returns no answers or preview indices. */
final class NumericPracticeCheckWire {
    private final NumericPracticeWire.NativeCall call;
    NumericPracticeCheckWire(){this(PuzzleMechanicsNative::handlePracticeCheckV1);}
    NumericPracticeCheckWire(NumericPracticeWire.NativeCall call){this.call=Objects.requireNonNull(call);}
    static final class Preview {
        final int wrongCount;
        private final NumericPracticeSession original;
        private final String identity;
        private Preview(NumericPracticeSession session,String identity,int count){original=session;this.identity=identity;wrongCount=count;}
    }
    private static String tuple(NumericPracticeSession session,String identity){
        if(session==null||session.board.family!=NumericPracticeFamily.CAGE_MATH||
            identity==null||!identity.matches("[0-9a-f]{64}"))throw new IllegalArgumentException("Invalid local Check identity");
        return "\"family\":\"cageMath\",\"recipeVersion\":2,\"difficulty\":\""+session.board.band+
            "\",\"seed\":\""+session.board.seed+"\",\"recordIdentity\":\""+identity+"\",\"entries\":"+Arrays.toString(session.entries());
    }
    private JSONObject response(String request) throws Exception {
        byte[] raw=call.handle(request.getBytes(StandardCharsets.UTF_8));
        if(raw==null||raw.length==0||raw.length>65536)throw new IllegalStateException("Invalid Check response size");
        String text=StandardCharsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(raw)).toString();
        StrictJson.requireObject(text);JSONObject obj=new JSONObject(text);
        if(!text.equals(obj.toString())||integer(obj.get("schemaVersion"),1,1)!=1)
            throw new IllegalStateException("Invalid Check response");
        if(obj.has("error"))throw new IllegalArgumentException("Check unavailable for this input");
        return obj;
    }
    private static int integer(Object value,int min,int max){
        if(!(value instanceof Integer)||((Integer)value)<min||((Integer)value)>max)
            throw new IllegalStateException("Noncanonical Check integer");
        return (Integer)value;
    }
    Preview check(NumericPracticeSession session,String identity)throws Exception{
        JSONObject result=response("{\"schemaVersion\":1,\"operation\":\"check\","+tuple(session,identity)+"}");
        if(result.length()!=2||!result.has("wrongCount"))throw new IllegalStateException("Unexpected Check fields");
        int filled=0;Integer[] entries=session.entries(),givens=session.board.givens();
        for(int i=0;i<entries.length;i++)if(entries[i]!=null&&givens[i]==null)filled++;
        return new Preview(session,identity,integer(result.get("wrongCount"),0,filled));
    }
    Integer[] removeWrong(NumericPracticeSession current,String identity,Preview preview,boolean confirmed)throws Exception{
        if(!confirmed||preview==null||preview.original!=current||!Objects.equals(identity,preview.identity))
            throw new IllegalArgumentException("Stale or unconfirmed Check preview");
        String original=tuple(current,identity);
        JSONObject result=response("{\"schemaVersion\":1,\"operation\":\"removeWrong\","+original+
            ",\"confirmed\":true,\"preview\":{"+original+",\"wrongCount\":"+preview.wrongCount+"}}");
        if(result.length()!=2||!result.has("entries"))throw new IllegalStateException("Unexpected removal fields");
        JSONArray array=result.getJSONArray("entries");Integer[] before=current.entries(),givens=current.board.givens(),after=new Integer[before.length];
        if(array.length()!=before.length)throw new IllegalStateException("Wrong removal entry count");
        int removed=0;
        for(int i=0;i<after.length;i++){
            Object value=array.get(i);after[i]=value==JSONObject.NULL?null:integer(value,1,current.board.size);
            if(!Objects.equals(before[i],after[i])){
                if(givens[i]!=null||before[i]==null||after[i]!=null)throw new IllegalStateException("Removal changed or supplied a digit");
                removed++;
            }
        }
        if(removed!=preview.wrongCount)throw new IllegalStateException("Removal differs from confirmed count");
        return after;
    }
}
