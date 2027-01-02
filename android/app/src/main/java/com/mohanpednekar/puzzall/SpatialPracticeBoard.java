package com.mohanpednekar.puzzall;

import java.util.*;
import org.json.*;

/** Typed public geometry; the shared engine exclusively decides edits and completion. */
final class SpatialPracticeBoard {
    final SpatialPracticeWire.Family family;
    final String band,seed;
    final int size;
    final boolean solved;
    private final Integer[] givens,edited;
    private final int[] layout,symbols,openings,conflicts,completed,anchors;
    private final List<List<String>> orientations;
    private final String geometry;
    SpatialPracticeBoard(SpatialPracticeWire.Family family,JSONObject result)throws Exception{
        this.family=family;band=MovePracticeWire.string(result.get("difficulty"));seed=MovePracticeWire.string(result.get("seed"));
        JSONObject p=result.getJSONObject("spatial");
        size=MovePracticeWire.integer(p.get("size"),5,16);
        int count=size*size;
        Object done=p.get("solved");if(!(done instanceof Boolean))throw new IllegalArgumentException("Invalid solved state");solved=(boolean)done;
        symbols=ints(p.getJSONArray("symbols"),0,8,8,true);
        givens=entries(p.getJSONArray("givens"),count);
        layout=p.has("layout")?ints(p.getJSONArray("layout"),0,family==SpatialPracticeWire.Family.MAZE?15:25,count,false):null;
        openings=p.has("openings")?ints(p.getJSONArray("openings"),0,count-1,2,true):null;
        conflicts=p.has("conflicts")?ints(p.getJSONArray("conflicts"),0,count-1,count,true):new int[0];
        completed=p.has("completedPieces")?ints(p.getJSONArray("completedPieces"),0,7,8,true):new int[0];
        anchors=p.has("legalAnchors")?ints(p.getJSONArray("legalAnchors"),0,count-1,count,true):null;
        edited=p.has("editedEntries")?entries(p.getJSONArray("editedEntries"),count):null;
        List<List<String>> o=new ArrayList<>();
        if(family==SpatialPracticeWire.Family.SHAPE){
            if(layout!=null||openings!=null||!p.has("pieces")||!p.has("pieceOrientations"))throw new IllegalArgumentException("Invalid shape geometry");
            JSONArray pieces=p.getJSONArray("pieces"),all=p.getJSONArray("pieceOrientations");
            if(pieces.length()<2||pieces.length()>8||pieces.length()!=all.length())throw new IllegalArgumentException("Invalid piece count");
            for(int i=0;i<pieces.length();i++){
                String base=shape(pieces.getJSONArray(i));JSONArray options=all.getJSONArray(i);
                if(options.length()<1||options.length()>8)throw new IllegalArgumentException("Invalid orientation count");
                List<String> list=new ArrayList<>();
                for(int j=0;j<options.length();j++){
                    String form=shape(options.getJSONArray(j));if(list.contains(form))throw new IllegalArgumentException("Duplicate orientation");list.add(form);
                }
                if(!list.contains(base))throw new IllegalArgumentException("Missing base shape");
                o.add(Collections.unmodifiableList(list));
            }
        }else{
            if(layout==null||layout.length!=count||p.has("pieces")||p.has("pieceOrientations")||anchors!=null)throw new IllegalArgumentException("Invalid grid geometry");
            if(family==SpatialPracticeWire.Family.MAZE?(openings==null||openings.length!=2||edited!=null):openings!=null)
                throw new IllegalArgumentException("Invalid openings");
        }
        orientations=Collections.unmodifiableList(o);
        geometry=Arrays.toString(givens)+Arrays.toString(symbols)+Arrays.toString(layout)+Arrays.toString(openings)+orientations;
    }
    private Integer[] entries(JSONArray j,int count)throws Exception{
        if(j.length()!=count)throw new IllegalArgumentException("Wrong board length");
        Integer[] a=new Integer[count];for(int i=0;i<count;i++)if(!j.isNull(i))a[i]=MovePracticeWire.integer(j.get(i),0,8);return a;
    }
    static int[] ints(JSONArray j,int min,int max,int limit,boolean unique)throws Exception{
        if(j.length()>limit)throw new IllegalArgumentException("Oversized array");
        int[] a=new int[j.length()];Set<Integer> seen=new HashSet<>();
        for(int i=0;i<a.length;i++){a[i]=MovePracticeWire.integer(j.get(i),min,max);if(unique&&!seen.add(a[i]))throw new IllegalArgumentException("Duplicate index");}return a;
    }
    private static String shape(JSONArray j)throws Exception{
        if(j.length()<3||j.length()>5)throw new IllegalArgumentException("Invalid piece");
        Set<Integer> points=new TreeSet<>();int rows=0,cols=0;
        for(int i=0;i<j.length();i++){
            JSONArray cell=j.getJSONArray(i);if(cell.length()!=2)throw new IllegalArgumentException("Invalid point");
            int r=MovePracticeWire.integer(cell.get(0),0,7),c=MovePracticeWire.integer(cell.get(1),0,7);
            if(!points.add(8*r+c))throw new IllegalArgumentException("Duplicate piece point");
            rows=Math.max(rows,r+1);cols=Math.max(cols,c+1);
        }
        StringJoiner lines=new StringJoiner("\n");
        for(int r=0;r<rows;r++){StringBuilder line=new StringBuilder();for(int c=0;c<cols;c++)line.append(points.contains(8*r+c)?"■":"·");lines.add(line);}
        return lines.toString();
    }
    Integer[] givens(){return givens.clone();}
    Integer[] edited(){return edited==null?null:edited.clone();}
    int[] symbols(){return symbols.clone();}
    int[] conflicts(){return conflicts.clone();}
    int[] anchors(){return anchors==null?null:anchors.clone();}
    int region(int i){return layout[i];}
    int mask(int i){return layout[i];}
    boolean opening(int i){return openings!=null&&Arrays.stream(openings).anyMatch(x->x==i);}
    List<List<String>> orientations(){return orientations;}
    boolean fixed(int i){return givens[i]!=null;}
    void samePuzzle(SpatialPracticeBoard other){
        if(other.family!=family||other.size!=size||!other.band.equals(band)||!other.seed.equals(seed)||!geometry.equals(other.geometry))throw new IllegalStateException("Spatial replay changed puzzle");
    }
    /** Only for drawing public corridors; engine validates every actual edge. */
    int[] displayedNeighbours(int i){
        if(family!=SpatialPracticeWire.Family.MAZE)return new int[0];
        int m=mask(i),r=i/size,c=i%size;int[] a=new int[4];int n=0;
        if((m&1)!=0&&r>0)a[n++]=i-size;
        if((m&2)!=0&&c<size-1)a[n++]=i+1;
        if((m&4)!=0&&r<size-1)a[n++]=i+size;
        if((m&8)!=0&&c>0)a[n++]=i-1;
        return Arrays.copyOf(a,n);
    }
}
