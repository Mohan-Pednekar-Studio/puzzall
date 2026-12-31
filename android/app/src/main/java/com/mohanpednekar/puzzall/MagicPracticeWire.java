package com.mohanpednekar.puzzall;

import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import java.nio.ByteBuffer;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Iterator;
import java.util.Set;
import org.json.JSONArray;
import org.json.JSONObject;

/** Exact input-only V2 Magic Square consumer. No other puzzle families or legacy solution-bearing API. */
final class MagicPracticeWire {
    static final String FAMILY="magicSquare";
    static final int RECIPE=2;
    interface NativeCall { byte[] handle(byte[] request); }
    private final NativeCall nativeCall;
    MagicPracticeWire() { this(PuzzleMechanicsNative::handlePracticeV2); }
    MagicPracticeWire(NativeCall nativeCall) {
        if(nativeCall==null) throw new IllegalArgumentException("Missing mechanics");
        this.nativeCall=nativeCall;
    }
    static boolean supports(String band) { return "beginner".equals(band)||"easy".equals(band); }
    static void requireSeed(String seed) {
        if(seed==null||!seed.matches("0|[1-9][0-9]{0,19}")||
            !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed))
            throw new IllegalArgumentException("Invalid canonical seed");
    }
    static boolean validCount(int count) { return count==9||count==16||count==25; }
    static boolean contains(int[] values,int v) { for(int n:values) if(n==v) return true;return false; }

    static final class Board {
        final String band,seed; final int size,target; final boolean solved;
        private final int[] symbols,conflicts;
        private final Integer[] givens;
        private Board(String band,String seed,int size,int target,boolean solved,int[] symbols,Integer[] givens,int[] conflicts) {
            this.band=band;this.seed=seed;this.size=size;this.target=target;this.solved=solved;
            this.symbols=symbols.clone();this.givens=givens.clone();this.conflicts=conflicts.clone();
        }
        int[] symbols() { return symbols.clone(); }
        Integer[] givens() { return givens.clone(); }
        int[] conflicts() { return conflicts.clone(); }
        void requireSamePuzzle(Board other) {
            if(other==null||!band.equals(other.band)||!seed.equals(other.seed)||size!=other.size||target!=other.target||
                !Arrays.equals(symbols,other.symbols)||!Arrays.equals(givens,other.givens))
                throw new IllegalStateException("Replay changed puzzle identity");
        }
        boolean sameVisibleState(Board other) {
            requireSamePuzzle(other);return solved==other.solved&&Arrays.equals(conflicts,other.conflicts);
        }
    }
    Board generate(String band,String rootSeed) throws Exception { return request(band,rootSeed,null); }
    Board evaluate(String band,String seed,Integer[] entries) throws Exception {
        if(entries==null||!validCount(entries.length)) throw new IllegalArgumentException("Invalid entries count");
        entries=entries.clone();
        for(Integer entry:entries) if(entry!=null&&(entry<1||entry>entries.length))
            throw new IllegalArgumentException("Invalid cell value");
        return request(band,seed,entries);
    }
    private Board request(String band,String seed,Integer[] entries) throws Exception {
        if(!supports(band)) throw new IllegalArgumentException("Unsupported practice band");
        requireSeed(seed);
        String body="{\"schemaVersion\":2,\"family\":\"magicSquare\",\"recipeVersion\":2,\"operation\":\""+
            (entries==null?"generate":"evaluate")+"\",\"difficulty\":\""+band+"\",\"seed\":\""+seed+"\""+
            (entries==null?"":",\"entries\":"+Arrays.toString(entries))+"}";
        byte[] input=body.getBytes(StandardCharsets.UTF_8);
        if(input.length>4096) throw new IllegalArgumentException("Request too large");
        byte[] result=nativeCall.handle(input);
        if(result==null||result.length==0||result.length>65536) throw new IllegalStateException("Invalid mechanics response size");
        String raw=StandardCharsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(result)).toString();
        return parse(raw,band,seed,entries==null);
    }
    private static Board parse(String raw,String band,String requestedSeed,boolean generate) throws Exception {
        StrictJson.requireObject(raw);JSONObject r=new JSONObject(raw);
        if(!raw.equals(r.toString())) throw new IllegalStateException("Noncanonical mechanics response");
        exactInt(r.get("schemaVersion"),2,2);
        if(r.has("error")) {
            keys(r,"schemaVersion","error");
            String reason=string(r.get("error"));
            if(!Arrays.asList("requestTooLarge","invalidRequest","unsupportedSchema","unsupportedRecipe",
                "unsupportedDifficulty","invalidSeed","invalidInput","unavailable").contains(reason))
                throw new IllegalStateException("Unknown mechanics error");
            throw new IllegalArgumentException("Mechanics rejected request: "+reason);
        }
        keys(r,"schemaVersion","family","recipeVersion","difficulty","seed","numeric");
        if(!FAMILY.equals(string(r.get("family")))||exactInt(r.get("recipeVersion"),RECIPE,RECIPE)!=RECIPE||
            !band.equals(string(r.get("difficulty")))) throw new IllegalStateException("Wrong mechanics identity");
        String seed=string(r.get("seed"));requireSeed(seed);
        if(!generate&&!requestedSeed.equals(seed)) throw new IllegalStateException("Wrong accepted seed");
        JSONObject b=r.getJSONObject("numeric");keys(b,"size","symbols","target","givens","conflicts","solved");
        int size=exactInt(b.get("size"),3,5),count=size*size;
        int[] symbols=ints(b.getJSONArray("symbols"),count,count,1,count);
        JSONArray values=b.getJSONArray("givens");
        if(values.length()!=count) throw new IllegalStateException("Wrong givens count");
        Integer[] givens=new Integer[count];
        for(int i=0;i<count;i++) if(!values.isNull(i)) {
            int value=exactInt(values.get(i),1,count);
            if(!contains(symbols,value)) throw new IllegalStateException("Unknown given");givens[i]=value;
        }
        int[] conflicts=ints(b.getJSONArray("conflicts"),0,count,0,count-1);
        Object solved=b.get("solved");
        if(!(solved instanceof Boolean)||((Boolean)solved&&conflicts.length>0)) throw new IllegalStateException("Invalid solved state");
        return new Board(band,seed,size,exactInt(b.get("target"),1,1000),(Boolean)solved,symbols,givens,conflicts);
    }
    private static void keys(JSONObject obj,String... names) {
        Set<String> expected=new HashSet<>(Arrays.asList(names));Iterator<String> i=obj.keys();
        while(i.hasNext()) if(!expected.remove(i.next())) throw new IllegalStateException("Unexpected mechanics field");
        if(!expected.isEmpty()) throw new IllegalStateException("Missing mechanics field");
    }
    private static String string(Object o) {
        if(!(o instanceof String)) throw new IllegalStateException("Expected string");return (String)o;
    }
    private static int exactInt(Object o,int min,int max) {
        if(!(o instanceof Integer)&&!(o instanceof Long)) throw new IllegalStateException("Expected exact integer");
        long n=((Number)o).longValue();if(n<min||n>max) throw new IllegalStateException("Integer out of range");return (int)n;
    }
    private static int[] ints(JSONArray a,int min,int max,int low,int high) throws Exception {
        if(a.length()<min||a.length()>max) throw new IllegalStateException("Wrong array length");
        int[] v=new int[a.length()];Set<Integer> seen=new HashSet<>();
        for(int i=0;i<v.length;i++) { v[i]=exactInt(a.get(i),low,high);if(!seen.add(v[i])) throw new IllegalStateException("Duplicate array value"); }
        return v;
    }
}
