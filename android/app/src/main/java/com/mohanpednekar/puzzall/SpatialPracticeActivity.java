package com.mohanpednekar.puzzall;

import android.app.Activity;
import android.app.AlertDialog;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.*;
import java.security.SecureRandom;
import java.util.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Native presentation over the pinned input-only spatial engine; no native
 * rule solver, answers, account state, purchases or rank mutations. */
public final class SpatialPracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private final List<Button> familyButtons=new ArrayList<>();
    private final int gold=0xffffc468,ink=0xfff3f4fa;
    private final int[] palette={0xff616161,0xff176ea4,0xff98465f,0xff277c51,0xff987620,0xff7544a8,0xffa45122,0xff3b7580,0xff45518b};
    private LinearLayout page,controls;
    private TextView title,status;
    private SpatialPracticeWire wire;
    private SpatialPracticeStore store;
    private SpatialPracticeStore.Observation observation;
    private boolean busy;
    private int colour=1,piece=1,orientation=0,mazeSelected=-1;
    private int[] anchors=new int[0];
    @Override public void onCreate(Bundle saved){
        super.onCreate(saved);ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(dp(16),dp(16),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        page.addView(label("Puzzall",28,gold));page.addView(button("Number puzzles",this::finish));page.addView(label("Spatial puzzles",20,ink));
        for(SpatialPracticeWire.Family f:SpatialPracticeWire.Family.values()){Button b=button(f.title,()->choose(f));familyButtons.add(b);page.addView(b);}
        title=label("",22,gold);page.addView(title);status=label("Choose a puzzle",16,ink);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        controls=new LinearLayout(this);controls.setOrientation(LinearLayout.VERTICAL);page.addView(controls);
        if(saved!=null)for(SpatialPracticeWire.Family f:SpatialPracticeWire.Family.values())if(f.name().equals(saved.getString("spatialFamily"))){choose(f);return;}
    }
    @Override protected void onSaveInstanceState(Bundle b){super.onSaveInstanceState(b);if(wire!=null)b.putString("spatialFamily",wire.family.name());}
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView label(String text,int size,int color){TextView v=new TextView(this);v.setText(text);v.setTextSize(size);v.setTextColor(color);v.setPadding(0,dp(5),0,dp(5));return v;}
    private Button button(String text,Runnable action){Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setSoundEffectsEnabled(false);b.setHapticFeedbackEnabled(false);b.setMinHeight(dp(48));b.setMinWidth(0);b.setGravity(Gravity.CENTER);b.setOnClickListener(v->action.run());return b;}
    private void choose(SpatialPracticeWire.Family f){
        if(busy)return;wire=new SpatialPracticeWire(f);store=new SpatialPracticeStore(wire,NumericPracticeAtomicFile.openSpatialRecord(getNoBackupFilesDir(),f));observation=null;
        colour=1;piece=1;orientation=0;mazeSelected=-1;anchors=new int[0];title.setText(f.title);run("Opening saved puzzle…",store::load);
    }
    private interface Work{SpatialPracticeStore.Observation work()throws Exception;}
    private void run(String pending,Work work){
        if(busy)return;busy=true;status.setText(pending);render();
        final int chosenPiece=piece,chosenOrientation=orientation;
        ENGINE.execute(()->{
            SpatialPracticeStore.Observation result=null;int[] nextAnchors=new int[0];boolean failed=false;
            try{result=work.work();if(result.game!=null && wire.family==SpatialPracticeWire.Family.SHAPE&&!result.game.board.solved){
                int p=Math.min(chosenPiece,result.game.board.orientations().size());int o=Math.min(chosenOrientation,result.game.board.orientations().get(p-1).size()-1);nextAnchors=result.game.anchors(wire,p,o);
            }}catch(Exception|LinkageError e){failed=true;}
            final SpatialPracticeStore.Observation next=result;final boolean problem=failed;final int[] available=nextAnchors;
            runOnUiThread(()->{
                if(isFinishing()||isDestroyed())return;busy=false;
                if(problem){observation=null;anchors=new int[0];status.setText("Saved puzzle or edit could not be confirmed. Reload before continuing.");}
                else{observation=next;anchors=available;
                    if(next.game!=null&&wire.family==SpatialPracticeWire.Family.SHAPE){
                        piece=Math.min(piece,next.game.board.orientations().size());orientation=Math.min(orientation,next.game.board.orientations().get(piece-1).size()-1);
                    }
                    status.setText(next.game==null?"Choose difficulty":next.game.board.solved?"Solved!":next.game.moves()>=SpatialPracticeStore.MAX_ACTIONS?"Restart to begin a new edit history.":instructions());
                }
                render();
            });
        });
    }
    private String instructions(){
        switch(wire.family){
            case MAP:return "Choose a colour and tap a region.";
            case SHAPE:return "Choose and turn a piece, then tap a marked anchor.";
            default:return "Select a maze cell, then an adjoining open corridor.";
        }
    }
    private void generate(String band){
        if(busy||observation==null)return;
        Runnable begin=()->{
            SpatialPracticeStore.Observation old=observation;String root=Long.toUnsignedString(random.nextLong());piece=1;orientation=0;mazeSelected=-1;
            run("Preparing puzzle…",()->store.commit(old,SpatialPracticeStore.Game.generate(wire,band,root),true));
        };
        if(observation.game!=null&&observation.game.moves()>0&&!observation.game.board.solved)
            new AlertDialog.Builder(this).setTitle("Replace unfinished puzzle?").setMessage("Your old puzzle stays saved until a new one is ready.")
            .setPositiveButton("Start new",(d,w)->begin.run()).setNegativeButton("Keep playing",null).show();else begin.run();
    }
    private void edit(int... action){
        if(busy||observation==null||observation.game==null)return;
        SpatialPracticeStore.Observation old=observation;run("Applying edit…",()->store.commit(old,old.game.apply(wire,action),false));
    }
    private void undo(){if(busy||observation==null||observation.game==null)return;SpatialPracticeStore.Observation old=observation;run("Undoing edit…",()->store.commit(old,old.game.undo(wire),false));}
    private void restart(){
        if(busy||observation==null||observation.game==null)return;
        new AlertDialog.Builder(this).setTitle("Restart this puzzle?").setMessage("The board stays the same; only your edits are cleared.")
        .setPositiveButton("Restart",(d,w)->{SpatialPracticeStore.Observation old=observation;mazeSelected=-1;run("Restarting…",()->store.commit(old,old.game.restart(wire),false));})
        .setNegativeButton("Keep playing",null).show();
    }
    private void chooseOrientation(int p,int o){
        if(busy||observation==null||observation.game==null)return;piece=p;orientation=o;anchors=new int[0];
        SpatialPracticeStore.Observation old=observation;run("Finding legal anchors…",()->old);
    }
    private boolean contains(int[] a,int n){for(int x:a)if(x==n)return true;return false;}
    private boolean regionFixed(SpatialPracticeBoard b,int i){for(int j=0;j<b.size*b.size;j++)if(b.region(i)==b.region(j)&&b.fixed(j))return true;return false;}
    private boolean canEdit(){return !busy&&observation!=null&&observation.game!=null&&!observation.game.board.solved&&observation.game.moves()<SpatialPracticeStore.MAX_ACTIONS;}
    private void tap(int i){
        if(!canEdit())return;SpatialPracticeStore.Game g=observation.game;SpatialPracticeBoard b=g.board;
        switch(wire.family){
            case MAP:if(!regionFixed(b,i)&&!Objects.equals(g.value(i),colour==0?null:colour))edit(i,colour);break;
            case SHAPE:if(contains(anchors,i))edit(piece,orientation,i);break;
            case MAZE:
                if(mazeSelected>=0&&contains(b.displayedNeighbours(mazeSelected),i)){int from=mazeSelected;mazeSelected=i;edit(from,i);}
                else {mazeSelected=mazeSelected==i?-1:i;render();}break;
        }
    }
    private String cellName(SpatialPracticeBoard b,int i){return "Row "+(i/b.size+1)+", column "+(i%b.size+1);}
    private void render(){
        controls.removeAllViews();for(Button f:familyButtons)f.setEnabled(!busy);if(wire==null)return;
        if(observation==null){Button reload=button("Reload saved puzzle",()->run("Opening saved puzzle…",store::load));reload.setEnabled(!busy);controls.addView(reload);return;}
        for(String band:SpatialPracticeWire.bands(wire.family)){String[] labels={"Lunar","Solar","Stellar","Galactic","Cosmic"};Button b=button(labels[MovePracticeWire.LEVELS.indexOf(band)]+" · "+band,()->generate(band));b.setEnabled(!busy);controls.addView(b);}
        if(SpatialPracticeWire.bands(wire.family).isEmpty()){controls.addView(label("Shared catalogue unavailable",16,ink));return;}
        if(observation.game==null)return;
        SpatialPracticeStore.Game g=observation.game;SpatialPracticeBoard b=g.board;boolean active=canEdit();
        if(wire.family==SpatialPracticeWire.Family.MAP){
            LinearLayout row=new LinearLayout(this);for(int c=0;c<=4;c++){final int col=c;Button pick=button(c==0?"Clear":String.valueOf(c),()->{colour=col;render();});
                pick.setBackgroundColor(palette[c]);pick.setTextColor(Color.WHITE);pick.setContentDescription(c==0?"Clear region":"Colour "+c);pick.setSelected(colour==c);pick.setEnabled(active);row.addView(pick,new LinearLayout.LayoutParams(0,dp(52),1));}controls.addView(row);
            controls.addView(label(colour==0?"Clear region selected":"Colour "+colour+" selected",14,gold));
        }else if(wire.family==SpatialPracticeWire.Family.SHAPE){
            List<List<String>> shapes=b.orientations();
            for(int rowStart=0;rowStart<shapes.size();rowStart+=4){LinearLayout row=new LinearLayout(this);
                for(int k=rowStart;k<Math.min(rowStart+4,shapes.size());k++){int p=k+1;Button pick=button("Piece "+p+"\n"+shapes.get(k).get(p==piece?orientation:0),()->chooseOrientation(p,0));
                    pick.setContentDescription("Select piece "+p);pick.setSelected(p==piece);pick.setBackgroundColor(palette[p]);pick.setTextColor(Color.WHITE);pick.setEnabled(active);row.addView(pick,new LinearLayout.LayoutParams(0,dp(88),1));}controls.addView(row);}
            Button turn=button("Next orientation ("+(orientation+1)+"/"+shapes.get(piece-1).size()+")",()->chooseOrientation(piece,(orientation+1)%shapes.get(piece-1).size()));turn.setEnabled(active);controls.addView(turn);
            boolean placed=false;for(int i=0;i<b.size*b.size;i++)if(Objects.equals(g.value(i),piece)){placed=true;break;}
            Button remove=button("Remove selected piece",()->edit(piece,-1,-1));remove.setEnabled(active&&placed);controls.addView(remove);
        }
        HorizontalScrollView scroll=new HorizontalScrollView(this);GridLayout grid=new GridLayout(this);grid.setLayoutDirection(View.LAYOUT_DIRECTION_LTR);grid.setColumnCount(b.size);
        for(int i=0;i<b.size*b.size;i++){
            final int point=i;Button cell;
            if(wire.family==SpatialPracticeWire.Family.MAZE){
                cell=new MazeCell(g,i);cell.setMinWidth(0);cell.setMinHeight(dp(48));cell.setOnClickListener(v->tap(point));
                StringJoiner corridors=new StringJoiner(", "),traced=new StringJoiner(", ");
                for(int n:b.displayedNeighbours(i)){corridors.add(cellName(b,n));if(g.edge(i,n))traced.add(cellName(b,n));}
                cell.setContentDescription(cellName(b,i)+(b.opening(i)?", opening":"")+(mazeSelected==i?", selected":"")+", open to "+corridors+(traced.length()>0?", traced to "+traced:", no traced corridors"));cell.setEnabled(active);
            }else{
                Integer x=g.value(i);boolean legal=contains(anchors,i),bad=contains(b.conflicts(),i),fixed=b.fixed(i);
                String content=wire.family==SpatialPracticeWire.Family.MAP?String.valueOf((char)('A'+b.region(i)))+(x==null?"":"\n"+x):fixed?"":x==null?(legal?"•":""):(x+(legal?" •":""));
                cell=button(content,()->tap(point));cell.setTextColor(Color.WHITE);cell.setBackgroundColor(wire.family==SpatialPracticeWire.Family.SHAPE&&fixed?Color.TRANSPARENT:bad?0xffa72929:x==null?0xff424855:palette[x]);
                cell.setContentDescription(cellName(b,i)+(wire.family==SpatialPracticeWire.Family.MAP?", region "+(char)('A'+b.region(i)):"")+(x==null?", empty":", "+x)+(fixed?", fixed":"")+(bad?", conflict":"")+(legal?", legal anchor":""));
                cell.setEnabled(active&&(wire.family==SpatialPracticeWire.Family.MAP?!regionFixed(b,i):legal));
            }
            GridLayout.LayoutParams lp=new GridLayout.LayoutParams();lp.width=dp(54);lp.height=dp(54);lp.setMargins(dp(1),dp(1),dp(1),dp(1));grid.addView(cell,lp);
        }
        scroll.addView(grid);controls.addView(scroll);
        if(wire.family==SpatialPracticeWire.Family.MAZE&&mazeSelected>=0&&mazeSelected<b.size*b.size){
            controls.addView(label("Selected: "+cellName(b,mazeSelected),15,gold));
            for(int n:b.displayedNeighbours(mazeSelected)){int start=mazeSelected;Button link=button((g.edge(start,n)?"Erase ":"Trace ")+cellName(b,n),()->{mazeSelected=n;edit(start,n);});link.setEnabled(active);controls.addView(link);}
        }
        Button back=button("Undo",this::undo);back.setEnabled(!busy&&!b.solved&&g.moves()>0);controls.addView(back);
        Button reset=button("Restart",this::restart);reset.setEnabled(!busy&&g.moves()>0);controls.addView(reset);
        controls.addView(button("How to play",()->new AlertDialog.Builder(this).setTitle(wire.family.title).setMessage(rules()).setPositiveButton("Done",null).show()));
    }
    private String rules(){
        switch(wire.family){
            case MAP:return "Colour all regions using four colours. Regions sharing a border must have different colours.";
            case SHAPE:return "Fit every piece inside the outline. Choose an orientation and a marked anchor. Pieces cannot overlap.";
            default:return "Trace a connected route between the two openings without crossing a wall. Tap a traced corridor to remove it.";
        }
    }
    private final class MazeCell extends Button{
        final SpatialPracticeStore.Game game;final int cell;final Paint paint=new Paint(Paint.ANTI_ALIAS_FLAG);
        MazeCell(SpatialPracticeStore.Game game,int cell){super(SpatialPracticeActivity.this);this.game=game;this.cell=cell;setSoundEffectsEnabled(false);setHapticFeedbackEnabled(false);setBackgroundColor(0xff242d40);}
        @Override protected void onDraw(Canvas c){
            super.onDraw(c);float w=getWidth(),h=getHeight(),x=w/2,y=h/2;SpatialPracticeBoard b=game.board;int mask=b.mask(cell);
            paint.setColor(cell==mazeSelected?0xff697dba:0xff26354a);paint.setStyle(Paint.Style.FILL);c.drawRect(0,0,w,h,paint);
            paint.setStrokeWidth(dp(3));paint.setColor(ink);
            if((mask&1)==0)c.drawLine(0,0,w,0,paint);
            if((mask&2)==0)c.drawLine(w,0,w,h,paint);
            if((mask&4)==0)c.drawLine(0,h,w,h,paint);
            if((mask&8)==0)c.drawLine(0,0,0,h,paint);
            paint.setColor(gold);paint.setStrokeWidth(dp(6));paint.setStrokeCap(Paint.Cap.ROUND);
            for(int n:b.displayedNeighbours(cell))if(game.edge(cell,n)){float ex=x,ey=y;if(n==cell-b.size)ey=0;else if(n==cell+b.size)ey=h;else if(n<cell)ex=0;else ex=w;c.drawLine(x,y,ex,ey,paint);}
            if(b.opening(cell)){paint.setColor(0xff67d8ba);c.drawCircle(x,y,dp(5),paint);}
        }
    }
}
