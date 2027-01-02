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

/** Exact input-only V2 numeric consumer. No legacy solution-bearing API. */
final class NumericPracticeWire {
    static final int RECIPE=2;
    interface NativeCall { byte[] handle(byte[] request); }
    final NumericPracticeFamily family;
    private final NativeCall nativeCall;
    NumericPracticeWire(NumericPracticeFamily family) { this(family,PuzzleMechanicsNative::handlePracticeV2,false); }
    NumericPracticeWire(NumericPracticeFamily family,boolean internalPreview) { this(family,PuzzleMechanicsNative::handlePracticeV2,internalPreview); }
    NumericPracticeWire(NumericPracticeFamily family,NativeCall nativeCall) { this(family,nativeCall,false); }
    private NumericPracticeWire(NumericPracticeFamily family,NativeCall nativeCall,boolean internalPreview) {
        if(family==null||nativeCall==null) throw new IllegalArgumentException("Missing mechanics");
        if(family==NumericPracticeFamily.MINE&&!internalPreview)throw new IllegalArgumentException("Internal practice preview only");
        this.family=family;this.nativeCall=nativeCall;
    }
    static void requireSeed(String seed) {
        if(seed==null||!seed.matches("0|[1-9][0-9]{0,19}")||
            !Long.toUnsignedString(Long.parseUnsignedLong(seed)).equals(seed))
            throw new IllegalArgumentException("Invalid canonical seed");
    }
    static boolean contains(int[] values,int v) { for(int n:values) if(n==v) return true;return false; }

    /** A public directed clue. Its apex always points to the lesser cell. */
    static final class Inequality {
        final int less,greater;
        private Inequality(int less,int greater){this.less=less;this.greater=greater;}
        int first(){return Math.min(less,greater);}
        boolean horizontal(int size){return less/size==greater/size;}
        String glyph(int size){
            boolean lesserFirst=less==first();
            return horizontal(size)?(lesserFirst?"<":">"):(lesserFirst?"∧":"∨");
        }
        String relation(int cell,int size){
            if(cell!=less&&cell!=greater)return "";
            int other=cell==less?greater:less;
            return ", "+(cell==less?"less":"greater")+" than row "+(other/size+1)+", column "+(other%size+1);
        }
        @Override public boolean equals(Object o){
            return o instanceof Inequality&&((Inequality)o).less==less&&((Inequality)o).greater==greater;
        }
        @Override public int hashCode(){return 31*less+greater;}
    }

    /** Immutable public cage clue. Sum Cages still admits only add. */
    static final class SumCage {
        private final int[] cells;
        final int target;
        final String operation;
        private SumCage(int[] cells,int target,String operation){this.cells=cells.clone();this.target=target;this.operation=operation;}
        String glyph(){if(cells.length==1)return Integer.toString(target);
            return target+(operation.equals("add")?"+":operation.equals("subtract")?"−":operation.equals("multiply")?"×":"÷");}
        String spoken(){return operation.equals("add")?"sum":operation.equals("subtract")?"difference":operation.equals("multiply")?"product":"quotient";}
        int[] cells(){return cells.clone();}
        int anchor(){return Arrays.stream(cells).min().orElseThrow();}
        @Override public boolean equals(Object other){
            return other instanceof SumCage&&target==((SumCage)other).target&&operation.equals(((SumCage)other).operation)&&Arrays.equals(cells,((SumCage)other).cells);
        }
        @Override public int hashCode(){return 31*(31*target+Arrays.hashCode(cells))+operation.hashCode();}
    }

    static final class Board {
        final NumericPracticeFamily family; final String band,seed; final int size; final Integer target; final boolean solved;
        private final int[] symbols,conflicts,regions,dotLayout,markLayout,litCells;
        private final Integer[] givens;
        private final Inequality[] inequalities;
        private final int[][] rowClues,columnClues;
        private final SumCage[] cages;
        private final int[] cageAt;
        private Board(NumericPracticeFamily family,String band,String seed,int size,Integer target,boolean solved,int[] symbols,Integer[] givens,int[] conflicts,int[] regions,Inequality[] inequalities,int[][] rowClues,int[][] columnClues,int[] dotLayout,SumCage[] cages) {
            this(family,band,seed,size,target,solved,symbols,givens,conflicts,regions,inequalities,rowClues,columnClues,dotLayout,cages,null,null);
        }
        private Board(NumericPracticeFamily family,String band,String seed,int size,Integer target,boolean solved,int[] symbols,Integer[] givens,int[] conflicts,int[] regions,Inequality[] inequalities,int[][] rowClues,int[][] columnClues,int[] dotLayout,SumCage[] cages,int[] markLayout,int[] litCells) {
            this.family=family;this.band=band;this.seed=seed;this.size=size;this.target=target;this.solved=solved;
            this.symbols=symbols.clone();this.givens=givens.clone();this.conflicts=conflicts.clone();this.regions=regions==null?null:regions.clone();
            this.inequalities=inequalities==null?null:inequalities.clone();
            this.rowClues=copyClues(rowClues);this.columnClues=copyClues(columnClues);
            this.dotLayout=dotLayout==null?null:dotLayout.clone();
            this.markLayout=markLayout==null?null:markLayout.clone();this.litCells=litCells==null?null:litCells.clone();
            this.cages=cages==null?null:cages.clone();
            this.cageAt=cages==null?null:new int[size*size];
            if(cages!=null)for(int id=0;id<cages.length;id++)for(int cell:cages[id].cells)cageAt[cell]=id;
        }
        int[] symbols() { return symbols.clone(); }
        Integer[] givens() { return givens.clone(); }
        int[] conflicts() { return conflicts.clone(); }
        int[] regions() { return regions==null?null:regions.clone(); }
        Inequality[] inequalities(){return inequalities==null?null:inequalities.clone();}
        private static int[][] copyClues(int[][] clues){
            if(clues==null)return null;
            int[][] copy=new int[clues.length][];
            for(int i=0;i<clues.length;i++)copy[i]=clues[i].clone();
            return copy;
        }
        SumCage[] cages(){return cages==null?null:cages.clone();}
        int[] cageAt(){return cageAt==null?null:cageAt.clone();}
        String cageRelations(int cell){
            if(cageAt==null)return "";
            int id=cageAt[cell];SumCage cage=cages[id];
            StringBuilder label=new StringBuilder(", cage ").append(id+1).append(", ").append(cage.spoken()).append(" ").append(cage.target).append(", cells ");
            for(int i=0;i<cage.cells.length;i++){
                if(i>0)label.append("; ");
                int member=cage.cells[i];label.append("row ").append(member/size+1).append(" column ").append(member%size+1);
            }
            return label.toString();
        }
        int[] dotLayout(){return dotLayout==null?null:dotLayout.clone();}
        int[] markLayout(){return markLayout==null?null:markLayout.clone();}
        int[] litCells(){return litCells==null?null:litCells.clone();}
        String markRelations(int cell){
            if(!family.usesMarkGrid())return "";
            if(family==NumericPracticeFamily.NONOGRAM)
                return ", row runs "+Arrays.toString(rowClues[cell/size])+", column runs "+Arrays.toString(columnClues[cell%size]);
            if(family==NumericPracticeFamily.LIGHT_UP){
                int v=markLayout[cell];
                if(v!=-1)return v==-2?", wall":", wall clue "+v;
                return litCells!=null&&contains(litCells,cell)?", lit":", unlit";
            }
            if(family==NumericPracticeFamily.LONE_NUMBERS)return ", printed number "+markLayout[cell];
            if(family==NumericPracticeFamily.MINE&&markLayout[cell]>=0)return ", mine count "+markLayout[cell];
            return "";
        }
        String dotRelations(int cell){
            if(dotLayout==null)return "";
            StringBuilder s=new StringBuilder();
            int row=cell/size,col=cell%size;
            if(col>0)appendDotRelation(s,"left",dotLayout[cell-1]%3);
            if(col<size-1)appendDotRelation(s,"right",dotLayout[cell]%3);
            if(row>0)appendDotRelation(s,"above",dotLayout[cell-size]/3);
            if(row<size-1)appendDotRelation(s,"below",dotLayout[cell]/3);
            return s.toString();
        }
        private static void appendDotRelation(StringBuilder s,String side,int code){
            s.append(", ").append(side).append(": ").append(code==1?"white dot, consecutive":code==2?"black dot, double":"no dot, neither consecutive nor double");
        }
        int[][] rowClues(){return copyClues(rowClues);}
        int[][] columnClues(){return copyClues(columnClues);}
        String sightlineRelations(int cell){
            if(rowClues==null||family!=NumericPracticeFamily.SKYSCRAPERS)return "";
            int r=cell/size,c=cell%size;
            StringBuilder s=new StringBuilder();
            appendClue(s,"left",rowClues[r][0]);appendClue(s,"right",rowClues[r][1]);
            appendClue(s,"top",columnClues[c][0]);appendClue(s,"bottom",columnClues[c][1]);
            return s.toString();
        }
        private static void appendClue(StringBuilder s,String side,int clue){
            if(clue>0)s.append(", ").append(clue).append(" visible from ").append(side);
        }
        String inequalityRelations(int cell){
            if(inequalities==null)return "";
            StringBuilder text=new StringBuilder();
            for(Inequality clue:inequalities)text.append(clue.relation(cell,size));
            return text.toString();
        }
        void requireSamePuzzle(Board other) {
            if(other==null||family!=other.family||!band.equals(other.band)||!seed.equals(other.seed)||size!=other.size||!java.util.Objects.equals(target,other.target)||
                !Arrays.equals(regions,other.regions)||!Arrays.equals(inequalities,other.inequalities)||
                !Arrays.equals(markLayout,other.markLayout)||!Arrays.equals(dotLayout,other.dotLayout)||!Arrays.equals(cages,other.cages)||!Arrays.deepEquals(rowClues,other.rowClues)||!Arrays.deepEquals(columnClues,other.columnClues)||
                !Arrays.equals(symbols,other.symbols)||!Arrays.equals(givens,other.givens))
                throw new IllegalStateException("Replay changed puzzle identity");
        }
        boolean sameVisibleState(Board other) {
            requireSamePuzzle(other);return solved==other.solved&&Arrays.equals(conflicts,other.conflicts)&&Arrays.equals(litCells,other.litCells);
        }
    }
    Board generate(String band,String rootSeed) throws Exception { return request(band,rootSeed,null); }
    Board evaluate(String band,String seed,Integer[] entries) throws Exception {
        if(entries==null||!family.validCount(band,entries.length)) throw new IllegalArgumentException("Invalid entries count");
        entries=entries.clone();
        for(Integer entry:entries) if(entry!=null&&(entry<family.minSymbol()||entry>family.maxSymbol(entries.length)))
            throw new IllegalArgumentException("Invalid cell value");
        return request(band,seed,entries);
    }
    private Board request(String band,String seed,Integer[] entries) throws Exception {
        if(!family.supports(band)) throw new IllegalArgumentException("Unsupported practice band");
        requireSeed(seed);
        String body="{\"schemaVersion\":2,\"family\":\""+family.wireName+"\",\"recipeVersion\":2,\"operation\":\""+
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
    private Board parse(String raw,String band,String requestedSeed,boolean generate) throws Exception {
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
        keys(r,"schemaVersion","family","recipeVersion","difficulty","seed",family.usesMarkGrid()?"markGrid":"numeric");
        if(!family.wireName.equals(string(r.get("family")))||exactInt(r.get("recipeVersion"),RECIPE,RECIPE)!=RECIPE||
            !band.equals(string(r.get("difficulty")))) throw new IllegalStateException("Wrong mechanics identity");
        String seed=string(r.get("seed"));requireSeed(seed);
        if(!generate&&!requestedSeed.equals(seed)) throw new IllegalStateException("Wrong accepted seed");
        if(family.usesMarkGrid())return parseMarkGrid(r.getJSONObject("markGrid"),band,seed);
        JSONObject b=r.getJSONObject("numeric");
        boolean sudoku=family==NumericPracticeFamily.SUDOKU,knight=family==NumericPracticeFamily.KNIGHT,latin=family==NumericPracticeFamily.LATIN,binary=family==NumericPracticeFamily.BINARY,futoshiki=family==NumericPracticeFamily.FUTOSHIKI,skyscrapers=family==NumericPracticeFamily.SKYSCRAPERS,dots=family==NumericPracticeFamily.DOTS,jigsaw=family==NumericPracticeFamily.JIGSAW_SUDOKU,sumCages=family==NumericPracticeFamily.SUM_CAGES,cageMath=family==NumericPracticeFamily.CAGE_MATH;
        if(sumCages)keys(b,"size","symbols","regions","cages","givens","conflicts","solved");
        else if(cageMath)keys(b,"size","symbols","cages","givens","conflicts","solved");
        else if(sudoku||jigsaw) keys(b,"size","symbols","regions","givens","conflicts","solved");
        else if(dots)keys(b,"size","symbols","dotLayout","givens","conflicts","solved");
        else if(skyscrapers)keys(b,"size","symbols","rowClues","columnClues","givens","conflicts","solved");
        else if(futoshiki)keys(b,"size","symbols","inequalities","givens","conflicts","solved");
        else if(knight||latin||binary)keys(b,"size","symbols","givens","conflicts","solved");
        else keys(b,"size","symbols","target","givens","conflicts","solved");
        int size=cageMath?exactInt(b.get("size"),4,7):sumCages?exactInt(b.get("size"),6,9):jigsaw?exactInt(b.get("size"),6,9):(skyscrapers||dots)?exactInt(b.get("size"),4,7):futoshiki?exactInt(b.get("size"),4,7):binary?exactInt(b.get("size"),6,12):exactInt(b.get("size"),sudoku?9:knight||latin?5:3,sudoku?9:knight?6:latin?8:5),count=size*size;
        if(cageMath&&!family.validCount(band,count))throw new IllegalStateException("Wrong Cage Math geometry");
        if(sumCages&&!family.validCount(band,count))throw new IllegalStateException("Wrong Sum Cages geometry");
        if(jigsaw&&!family.validCount(band,count))throw new IllegalStateException("Wrong Jigsaw Sudoku geometry");
        if(dots&&!family.validCount(band,count))throw new IllegalStateException("Wrong Dots geometry");
        if(skyscrapers&&!family.validCount(band,count))throw new IllegalStateException("Wrong Skyscrapers geometry");
        if(binary&&!family.validCount(band,count))throw new IllegalStateException("Wrong Binary Puzzle geometry");
        if(futoshiki&&!family.validCount(band,count))throw new IllegalStateException("Wrong Futoshiki geometry");
        int max=family.maxSymbol(count);
        int[] symbols=binary?ints(b.getJSONArray("symbols"),2,2,0,1):ints(b.getJSONArray("symbols"),max,max,1,max);
        if(binary&&(symbols[0]!=0||symbols[1]!=1))throw new IllegalStateException("Wrong Binary Puzzle palette");
        if(latin)for(int i=0;i<max;i++)if(symbols[i]!=i+1)
            throw new IllegalStateException("Wrong Latin Square palette");
        if(futoshiki)for(int i=0;i<max;i++)if(symbols[i]!=i+1)
            throw new IllegalStateException("Wrong Futoshiki palette");
        if(skyscrapers)for(int i=0;i<max;i++)if(symbols[i]!=i+1)
            throw new IllegalStateException("Wrong Skyscrapers palette");
        int[] dotLayout=null;
        if(dots){
            for(int i=0;i<max;i++)if(symbols[i]!=i+1)throw new IllegalStateException("Wrong Dots palette");
            JSONArray layout=b.getJSONArray("dotLayout");
            if(layout.length()!=count)throw new IllegalStateException("Wrong Dots layout count");
            dotLayout=new int[count];
            for(int i=0;i<count;i++){
                int code=exactInt(layout.get(i),0,8);
                if((i%size==size-1&&code%3!=0)||(i/size==size-1&&code/3!=0))
                    throw new IllegalStateException("Outward Dots edge");
                dotLayout[i]=code;
            }
        }
        int[][] rowClues=null,columnClues=null;
        if(skyscrapers){
            rowClues=clues(b.getJSONArray("rowClues"),size);
            columnClues=clues(b.getJSONArray("columnClues"),size);
            boolean any=false;
            for(int[][] sides:new int[][][]{rowClues,columnClues})for(int[] pair:sides)
                if(pair[0]>0||pair[1]>0)any=true;
            if(!any)throw new IllegalStateException("Missing all sightline clues");
        }
        if(sumCages||cageMath)for(int i=0;i<max;i++)if(symbols[i]!=i+1)
            throw new IllegalStateException("Wrong Sum Cages palette");
        if(jigsaw)for(int i=0;i<max;i++)if(symbols[i]!=i+1)
            throw new IllegalStateException("Wrong Jigsaw Sudoku palette");
        // Sudoku's classic boxes are explicit engine geometry, not inferred at display time.
        int[] regions=null;
        if(sudoku) {
            JSONArray map=b.getJSONArray("regions");
            if(map.length()!=count)throw new IllegalStateException("Wrong region count");
            regions=new int[count];
            for(int i=0;i<count;i++) {
                regions[i]=exactInt(map.get(i),0,8);
                if(regions[i]!=(i/size/3)*3+(i%size/3))throw new IllegalStateException("Nonclassic region geometry");
            }
        }
        if(jigsaw){
            JSONArray map=b.getJSONArray("regions");
            if(map.length()!=count)throw new IllegalStateException("Wrong Jigsaw region count");
            regions=new int[count];
            for(int i=0;i<count;i++)regions[i]=exactInt(map.get(i),0,size-1);
            validateJigsawRegions(regions,size);
        }
        SumCage[] cages=null;
        if(sumCages){
            JSONArray map=b.getJSONArray("regions");
            if(map.length()!=count)throw new IllegalStateException("Wrong Sum Cages box count");
            regions=new int[count];
            int h=size==6?2:3,w=3;
            for(int i=0;i<count;i++){
                regions[i]=exactInt(map.get(i),0,size-1);
                if(regions[i]!=(i/size/h)*(size/w)+(i%size/w))throw new IllegalStateException("Wrong Sum Cages box geometry");
            }
            cages=parseCages(b.getJSONArray("cages"),size,false,band);
        }
        if(cageMath)cages=parseCages(b.getJSONArray("cages"),size,true,band);
        Inequality[] inequalities=null;
        if(futoshiki){
            JSONArray signs=b.getJSONArray("inequalities");
            if(signs.length()==0||signs.length()>2*size*(size-1))throw new IllegalStateException("Wrong Futoshiki sign count");
            inequalities=new Inequality[signs.length()];
            Set<Integer> pairs=new HashSet<>();
            for(int i=0;i<inequalities.length;i++){
                JSONObject sign=signs.getJSONObject(i);keys(sign,"less","greater");
                int less=exactInt(sign.get("less"),0,count-1),greater=exactInt(sign.get("greater"),0,count-1);
                if(Math.abs(less/size-greater/size)+Math.abs(less%size-greater%size)!=1||
                    !pairs.add(Math.min(less,greater)*count+Math.max(less,greater)))
                    throw new IllegalStateException("Invalid adjacent Futoshiki sign");
                inequalities[i]=new Inequality(less,greater);
            }
        }
        JSONArray values=b.getJSONArray("givens");
        if(values.length()!=count) throw new IllegalStateException("Wrong givens count");
        Integer[] givens=new Integer[count];
        for(int i=0;i<count;i++) if(!values.isNull(i)) {
            int value=exactInt(values.get(i),family.minSymbol(),max);
            if(!contains(symbols,value)) throw new IllegalStateException("Unknown given");givens[i]=value;
        }
        int[] conflicts=ints(b.getJSONArray("conflicts"),0,count,0,count-1);
        Object solved=b.get("solved");
        if(!(solved instanceof Boolean)||((Boolean)solved&&conflicts.length>0)) throw new IllegalStateException("Invalid solved state");
        return new Board(family,band,seed,size,(sudoku||knight||latin||binary||futoshiki||skyscrapers||dots||jigsaw||sumCages||cageMath)?null:exactInt(b.get("target"),1,1000),(Boolean)solved,symbols,givens,conflicts,regions,inequalities,rowClues,columnClues,dotLayout,cages);
    }
    private Board parseMarkGrid(JSONObject b,String band,String seed)throws Exception{
        boolean nonogram=family==NumericPracticeFamily.NONOGRAM,queens=family==NumericPracticeFamily.QUEENS,light=family==NumericPracticeFamily.LIGHT_UP,mine=family==NumericPracticeFamily.MINE;
        if(nonogram)keys(b,"size","symbols","givens","rowClues","columnClues","conflicts","solved");
        else if(queens)keys(b,"size","symbols","givens","conflicts","solved");
        else if(light)keys(b,"size","symbols","givens","layout","litCells","conflicts","solved");
        else keys(b,"size","symbols","givens","layout","conflicts","solved");
        int size=exactInt(b.get("size"),5,12),count=size*size;
        if(!family.validCount(band,count))throw new IllegalStateException("Invalid mark-grid geometry");
        int[] symbols=ints(b.getJSONArray("symbols"),2,2,0,1);
        if(symbols[0]!=0||symbols[1]!=1)throw new IllegalStateException("Invalid mark-grid symbols");
        JSONArray rawGivens=b.getJSONArray("givens");
        if(rawGivens.length()!=count)throw new IllegalStateException("Invalid mark-grid givens length");
        Integer[] givens=new Integer[count];
        int[] layout=null,lit=null;
        if(light||mine||family==NumericPracticeFamily.LONE_NUMBERS){
            JSONArray raw=b.getJSONArray("layout");
            if(raw.length()!=count)throw new IllegalStateException("Invalid mark-grid layout");
            layout=new int[count];
            for(int i=0;i<count;i++)layout[i]=exactInt(raw.get(i),light?-2:mine?-1:1,light?4:mine?8:size);
        }
        for(int i=0;i<count;i++){
            if(!rawGivens.isNull(i))givens[i]=exactInt(rawGivens.get(i),0,1);
            if(light||mine){
                if(layout[i]==-1?givens[i]!=null:!Integer.valueOf(0).equals(givens[i]))throw new IllegalStateException("Invalid fixed clue");
            }else if(queens){
                if(givens[i]!=null&&givens[i]!=1)throw new IllegalStateException("Invalid queen clue");
            }else if(givens[i]!=null)throw new IllegalStateException("Unexpected fixed mark");
        }
        if(light){
            lit=ints(b.getJSONArray("litCells"),0,count,0,count-1);
            for(int cell:lit)if(layout[cell]!=-1)throw new IllegalStateException("Lit wall");
        }
        int[][] rows=nonogram?runClues(b.getJSONArray("rowClues"),size):null,cols=nonogram?runClues(b.getJSONArray("columnClues"),size):null;
        int[] conflicts=ints(b.getJSONArray("conflicts"),0,count,0,count-1);
        Object solved=b.get("solved");
        if(!(solved instanceof Boolean)||((Boolean)solved&&conflicts.length>0))throw new IllegalStateException("Invalid solved state");
        return new Board(family,band,seed,size,null,(Boolean)solved,symbols,givens,conflicts,null,null,rows,cols,null,null,layout,lit);
    }
    private static int[][] runClues(JSONArray raw,int size)throws Exception{
        if(raw.length()!=size)throw new IllegalStateException("Invalid run clue count");
        int[][] result=new int[size][];
        for(int i=0;i<size;i++){
            JSONArray line=raw.getJSONArray(i);
            if(line.length()>(size+1)/2)throw new IllegalStateException("Too many runs");
            int[] runs=new int[line.length()];int total=Math.max(0,line.length()-1);
            for(int j=0;j<runs.length;j++){runs[j]=exactInt(line.get(j),1,size);total+=runs[j];}
            if(total>size)throw new IllegalStateException("Runs exceed line");
            result[i]=runs;
        }
        return result;
    }
    private static SumCage[] parseCages(JSONArray raw,int size,boolean arithmetic,String band)throws Exception{
        int count=size*size;if(raw.length()==0||raw.length()>count)throw new IllegalStateException("Wrong Sum Cages count");
        SumCage[] cages=new SumCage[raw.length()];
        boolean[] assigned=new boolean[count];
        for(int i=0;i<cages.length;i++){
            JSONObject clue=raw.getJSONObject(i);keys(clue,"cells","target","operation");
            String op=string(clue.get("operation"));
            if(!arithmetic&&!"add".equals(op))throw new IllegalStateException("Wrong Sum Cages operation");
            // Match the neutral engine: Solar may fold a singleton into a three-cell cage.
            int maximumMembers=arithmetic?("beginner".equals(band)?3:"easy".equals(band)?4:size):size;
            int[] cells=ints(clue.getJSONArray("cells"),1,maximumMembers,0,count-1);
            // ints() enforces unique cells. Include cross-cage uniqueness and full partition.
            boolean[] member=new boolean[count];
            for(int cell:cells){
                if(assigned[cell])throw new IllegalStateException("Overlapping Sum Cages");
                assigned[cell]=true;member[cell]=true;
            }
            int k=cells.length,target;
            if(!arithmetic)target=exactInt(clue.get("target"),k*(k+1)/2,k*(2*size-k+1)/2);
            else switch(op){
                case "add":target=exactInt(clue.get("target"),k,k*size);break;
                case "subtract":if(k!=2)throw new IllegalStateException("Subtraction needs two cells");
                    target=exactInt(clue.get("target"),1,size-1);break;
                case "divide":if(k!=2)throw new IllegalStateException("Division needs two cells");
                    target=exactInt(clue.get("target"),2,size);break;
                case "multiply":if(k<2)throw new IllegalStateException("Multiplication needs at least two cells");
                    target=exactInt(clue.get("target"),1,productBound(size,k));break;
                default:throw new IllegalStateException("Unsupported arithmetic cage operation");
            }
            boolean[] visited=new boolean[count];java.util.ArrayDeque<Integer> queue=new java.util.ArrayDeque<>();
            queue.add(cells[0]);visited[cells[0]]=true;int connected=0;
            while(!queue.isEmpty()){
                int cell=queue.removeFirst();connected++;int row=cell/size,col=cell%size;
                int[] neighbours={col>0?cell-1:-1,col<size-1?cell+1:-1,row>0?cell-size:-1,row<size-1?cell+size:-1};
                for(int next:neighbours)if(next>=0&&member[next]&&!visited[next]){visited[next]=true;queue.addLast(next);}
            }
            if(connected!=k)throw new IllegalStateException("Disconnected Sum Cages");
            cages[i]=new SumCage(cells,target,op);
        }
        for(boolean cell:assigned)if(!cell)throw new IllegalStateException("Incomplete Sum Cages partition");
        return cages;
    }
    private static int productBound(int size,int count){int result=1;for(int i=0;i<count;i++)result=Math.multiplyExact(result,size);return result;}
    private static void validateJigsawRegions(int[] regions,int size){
        for(int region=0;region<size;region++){
            int first=-1,total=0;
            for(int i=0;i<regions.length;i++)if(regions[i]==region){if(first<0)first=i;total++;}
            if(total!=size)throw new IllegalStateException("Wrong Jigsaw region cardinality");
            boolean[] visited=new boolean[regions.length];
            java.util.ArrayDeque<Integer> queue=new java.util.ArrayDeque<>();
            queue.add(first);visited[first]=true;int connected=0;
            while(!queue.isEmpty()){
                int cell=queue.removeFirst();connected++;int row=cell/size,col=cell%size;
                int[] neighbours={col>0?cell-1:-1,col<size-1?cell+1:-1,row>0?cell-size:-1,row<size-1?cell+size:-1};
                for(int next:neighbours)if(next>=0&&!visited[next]&&regions[next]==region){
                    visited[next]=true;queue.addLast(next);
                }
            }
            if(connected!=size)throw new IllegalStateException("Disconnected Jigsaw region");
        }
    }
    private static int[][] clues(JSONArray a,int size)throws Exception{
        if(a.length()!=size)throw new IllegalStateException("Wrong sightline count");
        int[][] clues=new int[size][2];
        for(int i=0;i<size;i++){
            JSONArray pair=a.getJSONArray(i);
            if(pair.length()!=2)throw new IllegalStateException("Wrong sightline pair");
            for(int j=0;j<2;j++)clues[i][j]=exactInt(pair.get(j),0,size);
        }
        return clues;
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
