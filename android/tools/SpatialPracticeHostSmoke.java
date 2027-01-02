package com.mohanpednekar.puzzall;
import java.util.*;
import com.mohanpednekar.puzzlemechanics.PuzzleMechanicsNative;
import org.json.*;
public final class SpatialPracticeHostSmoke {
 static void require(boolean x,String msg){if(!x)throw new AssertionError(msg);}
 static void parity(boolean internalPreview)throws Exception {
  // Fail the actual host/JNI verification if a new released family or
  // qualified band is missing from any Android renderer registry.
  Map<String,Set<String>> actual=new HashMap<>();
  for(NumericPracticeFamily f:NumericPracticeFamily.values()){
      String id=f==NumericPracticeFamily.BINARY?"takuzu":f==NumericPracticeFamily.DOTS?"kropki":f.wireName;
      if(!PuzzleProductCatalogue.isAdmitted(id,internalPreview))continue;
      Set<String> bands=new HashSet<>();
      for(String band:MovePracticeWire.LEVELS)if(f.supports(band))bands.add(band);
      require(actual.put(id,bands)==null,"Duplicate renderer "+id);
  }
  for(MovePracticeWire.Family f:MovePracticeWire.Family.values())
      if(PuzzleProductCatalogue.isAdmitted(f.wire,internalPreview))require(actual.put(f.wire,new HashSet<>(MovePracticeWire.bands(f)))==null,"Duplicate renderer "+f.wire);
  for(SpatialPracticeWire.Family f:SpatialPracticeWire.Family.values())
      require(actual.put(f.id,new HashSet<>(SpatialPracticeWire.bands(f)))==null,"Duplicate renderer "+f.id);
  require(actual.keySet().equals(internalPreview?PuzzleProductCatalogue.internalIds():PuzzleProductCatalogue.releasedIds()),"Released family parity drift "+actual.keySet());
  JSONObject catalogue=MovePracticeWire.object(PuzzleMechanicsNative.readPracticeCapabilitiesV1());
  JSONArray families=catalogue.getJSONArray("families");int count=0;
  for(int i=0;i<families.length();i++){
      JSONObject family=families.getJSONObject(i);String id=family.getString("id");
      if(!PuzzleProductCatalogue.isAdmitted(id,internalPreview))continue;
      Set<String> bands=new HashSet<>();JSONArray qualified=family.getJSONArray("qualifiedBands");
      for(int j=0;j<qualified.length();j++)bands.add(qualified.getString(j));
      require(!bands.isEmpty()&&bands.equals(actual.get(id)),"Qualified band parity drift "+id+" expected "+bands+" actual "+actual.get(id));
      count+=bands.size();
  }
  System.out.println("Actual "+(internalPreview?"internal":"released")+" catalogue parity "+actual.size()+" families / "+count+" bands");
 }
 public static void main(String[] args)throws Exception{
  int total=0;
  parity(false);parity(true);
  for(SpatialPracticeWire.Family f:SpatialPracticeWire.Family.values())for(String band:SpatialPracticeWire.bands(f)){
   SpatialPracticeWire w=new SpatialPracticeWire(f);
   SpatialPracticeStore.Game g=SpatialPracticeStore.Game.generate(w,band,"12648430");
   SpatialPracticeStore.Game initial=SpatialPracticeStore.Game.restore(w,g.record());g.board.samePuzzle(initial.board);
   int[] action=null,reverse=null;
   switch(f){
     case MAP:
       for(int i=0;i<g.board.size*g.board.size;i++)if(!g.board.fixed(i)){action=new int[]{i,g.board.symbols()[0]};reverse=new int[]{i,0};break;}
       break;
     case SHAPE:
       for(int o=0;o<g.board.orientations().get(0).size();o++){
           int[] anchors=g.anchors(w,1,o);if(anchors.length!=0){action=new int[]{1,o,anchors[0]};reverse=new int[]{1,-1,-1};break;}
       }
       break;
     case MAZE:
       int[] neighbours=g.board.displayedNeighbours(0);
       require(neighbours.length>0,"No displayed corridor");
       action=new int[]{0,neighbours[0]};reverse=action.clone();
       break;
   }
   require(action!=null,"No legal action "+f+" "+band);
   int[] invalid=f==SpatialPracticeWire.Family.MAP?new int[]{-1,1}:f==SpatialPracticeWire.Family.SHAPE?new int[]{1,99,0}:new int[]{0,g.board.size*g.board.size-1};
   try{g.apply(w,invalid);throw new AssertionError("Invalid action accepted");}catch(Exception expected){}
   SpatialPracticeStore.Game changed=g.apply(w,action);
   require(changed.moves()==1,"Move not saved");
   require(Arrays.equals(changed.record(),SpatialPracticeStore.Game.restore(w,changed.record()).record()),"Replay record mismatch");
   require(Arrays.equals(g.record(),changed.undo(w).record()),"Undo did not restore");
   SpatialPracticeStore.Game reversed=changed.apply(w,reverse);
   require(reversed.moves()==2,"Removal not accepted");
   if(f==SpatialPracticeWire.Family.MAZE)require(!reversed.edge(action[0],action[1]),"Edge not removed");
   else for(int i=0;i<g.board.size*g.board.size;i++)require(Objects.equals(g.value(i),reversed.value(i)),"Entries not restored");
   class Memory implements NumericPracticeStore.Backend{
      byte[] data; public byte[] read(){return data==null?null:data.clone();}public void write(byte[] b){data=b.clone();}
   }
   Memory m=new Memory();SpatialPracticeStore store=new SpatialPracticeStore(w,m);
   SpatialPracticeStore.Observation a=store.load(),stale=store.load();a=store.commit(a,g,true);
   try{store.commit(stale,g,true);throw new AssertionError("Stale write accepted");}catch(java.io.IOException expected){}
   a=store.commit(a,changed,false);require(Arrays.equals(store.load().game.record(),changed.record()),"Saved edit mismatch");
   m.data=new byte[]{1};try{store.load();throw new AssertionError("Corrupt record accepted");}catch(Exception expected){}
   require(m.data.length==1 && m.data[0]==1,"Corrupt record mutated");
   total++;System.out.println(f.id+"/"+band+" real JNI edit/replay/undo/remove and CAS/corruption");
  }
  require(total==6,"Missing qualified bands");
 }
}
