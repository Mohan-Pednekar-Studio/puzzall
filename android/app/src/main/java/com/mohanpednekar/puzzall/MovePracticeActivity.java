package com.mohanpednekar.puzzall;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.*;
import java.security.SecureRandom;
import java.util.*;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Native local renderer only. All legal moves and the board after a move are
 * supplied by PuzzleCore. Storage is isolated from numeric and phone saves. */
public final class MovePracticeActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private LinearLayout page,controls;
    private TextView title,status,goal;
    private MovePracticeWire.Family family;
    private MovePracticeWire wire;
    private MovePracticeStore store;
    private MovePracticeStore.Observation observation;
    private boolean busy;
    private final List<Button> familyButtons=new ArrayList<>();
    private Integer selected;
    private final int gold=0xffffc468,ink=0xfff3f4fa;
    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);page.setPadding(dp(16),dp(16),dp(16),dp(20));
        scroll.addView(page);setContentView(scroll);
        page.addView(label("Puzzall",28,gold));page.addView(button("Number puzzles",this::finish));
        page.addView(label("Move puzzles",20,ink));
        for(MovePracticeWire.Family f:MovePracticeWire.Family.values()){
            if(!PuzzleProductCatalogue.isAdmitted(f.wire,BuildConfig.INTERNAL_PUZZLE_PREVIEWS))continue;
            Button b=button(f.title,()->choose(f));familyButtons.add(b);page.addView(b);
        }
        title=label("",22,gold);page.addView(title);
        status=label("Choose a puzzle",16,ink);status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        goal=label("",16,gold);page.addView(goal);
        controls=new LinearLayout(this);controls.setOrientation(LinearLayout.VERTICAL);page.addView(controls);
        if(state!=null){String saved=state.getString("moveFamily");for(MovePracticeWire.Family f:MovePracticeWire.Family.values())if(f.name().equals(saved)){choose(f);return;}}
    }
    @Override protected void onSaveInstanceState(Bundle b){super.onSaveInstanceState(b);if(family!=null)b.putString("moveFamily",family.name());}
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView label(String text,int size,int color){TextView v=new TextView(this);v.setText(text);v.setTextSize(size);v.setTextColor(color);v.setPadding(0,dp(5),0,dp(5));return v;}
    private Button button(String text,Runnable action){Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setMinHeight(dp(48));b.setMinWidth(0);b.setGravity(Gravity.CENTER);b.setOnClickListener(v->action.run());return b;}

    private void choose(MovePracticeWire.Family next){
        if(busy||!PuzzleProductCatalogue.isAdmitted(next.wire,BuildConfig.INTERNAL_PUZZLE_PREVIEWS))return;
        family=next;wire=new MovePracticeWire(next,BuildConfig.INTERNAL_PUZZLE_PREVIEWS);store=new MovePracticeStore(next,wire,NumericPracticeAtomicFile.openMoveRecord(getNoBackupFilesDir(),next));observation=null;selected=null;
        title.setText(next.title);goal.setText("");run("Opening saved puzzle…",store::load);
    }
    private interface Work {MovePracticeStore.Observation work() throws Exception;}
    private void run(String pending,Work work){
        if(busy)return;busy=true;status.setText(pending);render();
        ENGINE.execute(()->{
            MovePracticeStore.Observation result=null;boolean failed=false;
            try{result=work.work();}catch(Exception|LinkageError e){failed=true;}
            final MovePracticeStore.Observation next=result;final boolean problem=failed;
            runOnUiThread(()->{
                if(isFinishing()||isDestroyed())return;
                busy=false;
                if(problem){observation=null;selected=null;status.setText("Saved puzzle or move could not be confirmed. Reload before continuing.");}
                else {observation=next;selected=null;status.setText(next.game==null?"Choose difficulty":next.game.board.solved?"Solved!":next.game.board.stuck?"No legal moves. Undo to try again.":"Choose a piece or pit.");}
                render();
            });
        });
    }
    private void generate(String band){
        if(busy||observation==null)return;
        Runnable begin=()->{
            MovePracticeStore.Observation expected=observation;String root=Long.toUnsignedString(random.nextLong());
            run("Preparing puzzle…",()->store.commit(expected,MovePracticeStore.Game.generate(wire,band,root),true));
        };
        if(observation.game!=null&&!observation.game.history.isEmpty()&&!observation.game.board.solved)
            new AlertDialog.Builder(this).setTitle("Replace unfinished puzzle?").setMessage("The current puzzle stays saved until a replacement is ready.").setPositiveButton("Start new",(d,w)->begin.run()).setNegativeButton("Keep playing",null).show();
        else begin.run();
    }
    private void tap(int point){
        if(busy||observation==null||observation.game==null)return;
        MovePracticeWire.Board board=observation.game.board;
        if(board.solved||board.stuck)return;
        for(MovePracticeWire.Move m:board.legal){
            if((family==MovePracticeWire.Family.SOW||family==MovePracticeWire.Family.STOREHOUSE||family==MovePracticeWire.Family.SLIDING)?m.from==point:
                    selected!=null&&m.from==selected&&m.to==point){play(m);return;}
        }
        if(selected!=null&&selected==point)selected=null;
        else if(board.legal.stream().anyMatch(m->m.from==point))selected=point;
        render();
    }
    private void play(MovePracticeWire.Move move){
        if(busy||observation==null||observation.game==null)return;
        MovePracticeStore.Observation expected=observation;
        run("Applying move…",()->store.commit(expected,expected.game.play(wire,move),false));
    }
    private void undo(){
        if(busy||observation==null||observation.game==null)return;
        MovePracticeStore.Observation expected=observation;
        run("Taking back move…",()->store.commit(expected,expected.game.undo(wire),false));
    }
    private void restart(){
        if(busy||observation==null||observation.game==null)return;
        new AlertDialog.Builder(this).setTitle("Restart this puzzle?").setMessage("The accepted puzzle stays the same; only your moves are cleared.")
            .setPositiveButton("Restart",(d,w)->{
                MovePracticeStore.Observation expected=observation;
                run("Restarting…",()->store.commit(expected,expected.game.restart(wire),false));
            }).setNegativeButton("Keep playing",null).show();
    }

    private void render(){
        controls.removeAllViews();
        for(Button b:familyButtons)b.setEnabled(!busy);
        if(family==null)return;
        if(observation==null){goal.setText("");Button reload=button("Reload saved puzzle",()->run("Opening saved puzzle…",store::load));reload.setEnabled(!busy);controls.addView(reload);return;}
        List<String> bands=MovePracticeWire.bands(family);
        if(bands.isEmpty()){controls.addView(label("Shared catalogue unavailable",16,ink));return;}
        String[] labels={"Lunar","Solar","Stellar","Galactic","Cosmic"};
        for(String band:bands){
            Button b=button(labels[MovePracticeWire.LEVELS.indexOf(band)]+" · "+band,()->generate(band));b.setEnabled(!busy);controls.addView(b);
        }
        if(observation.game==null){goal.setText("");return;}
        MovePracticeStore.Game game=observation.game;MovePracticeWire.Board board=game.board;
        goal.setText((board.moveLimit==null?board.movesMade+" moves":(board.moveLimit-board.movesMade)+" moves left")+(board.solved?" · Solved!":""));
        HorizontalScrollView scroll=new HorizontalScrollView(this);scroll.setFillViewport(false);
        GridLayout grid=new GridLayout(this);grid.setLayoutDirection(View.LAYOUT_DIRECTION_LTR);
        int n=board.size,cols=family==MovePracticeWire.Family.HANOI||family==MovePracticeWire.Family.JUGS?3:n;
        grid.setColumnCount(cols);
        int count=cols==3&&(family==MovePracticeWire.Family.HANOI||family==MovePracticeWire.Family.JUGS)?3:n*n;
        int[] layout=board.layout(),path=board.path();
        for(int i=0;i<count;i++){
            final int point=i;String label=cellLabel(board,i);
            boolean show=family==MovePracticeWire.Family.PEG?layout[i]!=0:
                    path==null||Arrays.stream(path).anyMatch(x->x==point);
            if(!show){
                View empty=new View(this);GridLayout.LayoutParams lp=new GridLayout.LayoutParams();lp.width=dp(62);lp.height=dp(62);grid.addView(empty,lp);continue;
            }
            Button cell=button(label,()->tap(point));
            cell.setContentDescription(cellDescription(board,i));
            boolean active=board.legal.stream().anyMatch(m->m.from==point||(selected!=null&&m.from==selected&&m.to==point));
            cell.setEnabled(!busy&&!board.solved&&!board.stuck&&active);
            if(selected!=null&&selected==i)cell.setTextColor(gold);
            GridLayout.LayoutParams lp=new GridLayout.LayoutParams();lp.width=dp(cols==3?100:62);lp.height=dp(cols==3?116:62);grid.addView(cell,lp);
        }
        scroll.addView(grid);controls.addView(scroll);
        if(selected!=null)controls.addView(label("Selected: "+cellDescription(board,selected),14,gold));
        Button list=button("Choose move",()->{
            String[] options=board.legal.stream().map(m->cellDescription(board,m.from)+(m.from==m.to?"":" → "+cellDescription(board,m.to))).toArray(String[]::new);
            new AlertDialog.Builder(this).setTitle("Legal moves").setItems(options,(d,i)->play(board.legal.get(i))).show();
        });list.setEnabled(!busy&&!board.legal.isEmpty());controls.addView(list);
        Button back=button("Undo",this::undo);back.setEnabled(!busy&&!board.solved&&!game.history.isEmpty());controls.addView(back);
        Button reset=button("Restart",this::restart);reset.setEnabled(!busy&&!game.history.isEmpty());controls.addView(reset);
        controls.addView(button("How to play",()->new AlertDialog.Builder(this).setTitle(family.title)
             .setMessage(rules()).setPositiveButton("Done",null).show()));
    }
    private String cellDescription(MovePracticeWire.Board b,int i){
        switch(family){
            case HANOI:
                StringJoiner discs=new StringJoiner(", ");
                for(int d=0;d<b.size;d++)if(b.value(d)==i)discs.add(String.valueOf(d+1));
                return "Peg "+(i+1)+(Objects.equals(b.target,i)?", goal":"")+(discs.length()==0?", empty":", discs "+discs);
            case JUGS: return "Jug "+(i+1)+", "+b.value(i)+" of "+b.layout()[i]+", target "+b.goals()[i];
            case SLIDING:return "Row "+(i/b.size+1)+", column "+(i%b.size+1)+", "+(b.value(i)==0?"empty slot":"tile "+b.value(i));
            case PEG: return "Row "+(i/b.size+1)+", column "+(i%b.size+1)+", "+(b.value(i)==1?"peg":"empty")+(Objects.equals(b.target,i)?", goal":"");
            default: return (Objects.equals(b.target,i)?"Store":"Pit "+(i+1))+", "+b.value(i)+" seeds";
        }
    }
    private String cellLabel(MovePracticeWire.Board b,int i){
        switch(family){
            case HANOI:
                StringBuilder t=new StringBuilder("Peg "+(i+1)+(Objects.equals(b.target,i)?" ★":""));
                for(int d=0;d<b.size;d++)if(b.value(d)==i)t.append('\n').append(String.join("",Collections.nCopies(d+1,"━")));
                return t.toString();
            case JUGS:return "Jug "+(i+1)+"\n"+b.value(i)+"/"+b.layout()[i]+"\n→ "+b.goals()[i];
            case SLIDING:return b.value(i)==0?"":String.valueOf(b.value(i));
            case PEG:return (b.value(i)==1?"●":"○")+(Objects.equals(b.target,i)?" ★":"");
            default:return (Objects.equals(b.target,i)?"★ ":"")+b.value(i);
        }
    }
    private String rules(){
        switch(family){
            case SLIDING:return "Slide a numbered tile into the empty space. Arrange every tile in order, leaving the empty space last.";
            case PEG:return "Jump a peg over a neighboring peg into an empty hole. Leave one peg at the marked goal.";
            case SOW:return "Choose a pit to sow its seeds. Gather all seeds in the marked store.";
            case STOREHOUSE:return "Sow from your row and capture across into the storehouse.";
            case HANOI:return "Choose a peg, then another. Move only the top disc; never place a larger disc on a smaller one. Build the tower on the marked peg.";
            default:return "Choose a jug and a destination. Pour until one empties or the other fills. Reach every shown target.";
        }
    }
}
