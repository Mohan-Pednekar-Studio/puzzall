package com.mohanpednekar.puzzall;

import android.app.Activity;
import android.app.AlertDialog;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.GridLayout;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import java.security.SecureRandom;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/** Independent local numeric practice; not the full Puzzall catalogue. */
public final class MainActivity extends Activity {
    private static final ExecutorService ENGINE=Executors.newSingleThreadExecutor();
    private final SecureRandom random=new SecureRandom();
    private NumericPracticeController controller;
    private NumericPracticeController.ViewState visible;
    private Button[] cells=new Button[0],numbers=new Button[0];
    private TextView[] horizontalSigns=new TextView[0],verticalSigns=new TextView[0];
    private TextView[][] skyClues=new TextView[0][];
    private Button lunar,solar,stellar,galactic,cosmic,magic,sudoku,knight,latin,binary,futoshiki,skyscrapers,dots,jigsaw,sumCages,cageMath,clear,undo,restart,reload,chooseSquare,help,cageRestart,check;
    private final java.util.EnumMap<NumericPracticeFamily,Button> markFamilies=new java.util.EnumMap<>(NumericPracticeFamily.class);
    private TextView[] markRows=new TextView[0],markColumns=new TextView[0];
    private GridLayout board,keypad;
    private LinearLayout page,playControls,cageTitleActions;
    private HorizontalScrollView boardScroll;
    private TextView status,target,selection,familyTitle,boardHint,cageCredit,practiceMode;
    private NumericPracticeFamily family=NumericPracticeFamily.MAGIC;
    private boolean busy;
    private boolean firstCageHelpPending;
    private int selected=-1,boardSize;
    private static final int ACCENT=0xffffa266,LIGHT=0xfff0f3fa,CONFLICT=0xffffb4b4;

    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        ScrollView scroll=new ScrollView(this);scroll.setFitsSystemWindows(true);
        page=new LinearLayout(this);page.setOrientation(LinearLayout.VERTICAL);
        page.setPadding(dp(16),dp(20),dp(16),dp(20));scroll.addView(page);setContentView(scroll);
        TextView title=label("Puzzall",28);title.setTextColor(ACCENT);page.addView(title);
        LinearLayout families=new LinearLayout(this);
        magic=button("Magic Square",()->open(NumericPracticeFamily.MAGIC));
        sudoku=button(name(NumericPracticeFamily.SUDOKU),()->open(NumericPracticeFamily.SUDOKU));
        families.addView(magic,new LinearLayout.LayoutParams(0,-2,1f));
        families.addView(sudoku,new LinearLayout.LayoutParams(0,-2,1f));page.addView(families);
        LinearLayout moreFamilies=new LinearLayout(this);
        knight=button(name(NumericPracticeFamily.KNIGHT),()->open(NumericPracticeFamily.KNIGHT));
        latin=button(name(NumericPracticeFamily.LATIN),()->open(NumericPracticeFamily.LATIN));
        moreFamilies.addView(knight,new LinearLayout.LayoutParams(0,-2,1f));
        moreFamilies.addView(latin,new LinearLayout.LayoutParams(0,-2,1f));page.addView(moreFamilies);
        LinearLayout lastFamilies=new LinearLayout(this);
        binary=button(name(NumericPracticeFamily.BINARY),()->open(NumericPracticeFamily.BINARY));
        futoshiki=button(name(NumericPracticeFamily.FUTOSHIKI),()->open(NumericPracticeFamily.FUTOSHIKI));
        lastFamilies.addView(binary,new LinearLayout.LayoutParams(0,-2,1f));
        lastFamilies.addView(futoshiki,new LinearLayout.LayoutParams(0,-2,1f));page.addView(lastFamilies);
        LinearLayout adjacentFamilies=new LinearLayout(this);
        skyscrapers=button(name(NumericPracticeFamily.SKYSCRAPERS),()->open(NumericPracticeFamily.SKYSCRAPERS));
        dots=button(name(NumericPracticeFamily.DOTS),()->open(NumericPracticeFamily.DOTS));
        adjacentFamilies.addView(skyscrapers,new LinearLayout.LayoutParams(0,-2,1f));
        adjacentFamilies.addView(dots,new LinearLayout.LayoutParams(0,-2,1f));page.addView(adjacentFamilies);
        jigsaw=button(name(NumericPracticeFamily.JIGSAW_SUDOKU),()->open(NumericPracticeFamily.JIGSAW_SUDOKU));
        LinearLayout cageFamilies=new LinearLayout(this);
        sumCages=button(name(NumericPracticeFamily.SUM_CAGES),()->open(NumericPracticeFamily.SUM_CAGES));
        cageFamilies.addView(jigsaw,new LinearLayout.LayoutParams(0,-2,1f));
        cageFamilies.addView(sumCages,new LinearLayout.LayoutParams(0,-2,1f));page.addView(cageFamilies);
        cageMath=button(name(NumericPracticeFamily.CAGE_MATH),()->open(NumericPracticeFamily.CAGE_MATH));
        page.addView(cageMath,new LinearLayout.LayoutParams(-1,-2));
        NumericPracticeFamily[] marked={NumericPracticeFamily.NONOGRAM,NumericPracticeFamily.QUEENS,NumericPracticeFamily.LIGHT_UP,NumericPracticeFamily.LONE_NUMBERS};
        for(int i=0;i<marked.length;i+=2){
            LinearLayout row=new LinearLayout(this);
            for(int j=i;j<i+2;j++){
                NumericPracticeFamily route=marked[j];
                Button b=button(name(route),()->open(route));
                markFamilies.put(route,b);row.addView(b,new LinearLayout.LayoutParams(0,-2,1f));
            }
            page.addView(row);
        }
        if(BuildConfig.INTERNAL_PUZZLE_PREVIEWS){
            Button b=button(name(NumericPracticeFamily.MINE),()->open(NumericPracticeFamily.MINE));
            markFamilies.put(NumericPracticeFamily.MINE,b);page.addView(b,new LinearLayout.LayoutParams(-1,-2));
        }
        page.addView(button("Move puzzles",()->startActivity(new android.content.Intent(this,MovePracticeActivity.class))));
        page.addView(button("Spatial puzzles",()->startActivity(new android.content.Intent(this,SpatialPracticeActivity.class))));
        familyTitle=label("",24);page.addView(familyTitle);
        cageCredit=label("Based on the puzzle known as KenKen, created by Tetsuya Miyamoto. KenKen is a trademark of KenKen Puzzle LLC. Puzzall is not affiliated with or endorsed by KenKen Puzzle LLC.",12);
        cageCredit.setVisibility(View.GONE);
        cageTitleActions=new LinearLayout(this);cageTitleActions.setVisibility(View.GONE);
        cageTitleActions.addView(button("How to play",this::rules),new LinearLayout.LayoutParams(0,-2,1f));
        check=button("Check",this::previewCheck);check.setVisibility(View.GONE);
        cageTitleActions.addView(check,new LinearLayout.LayoutParams(0,-2,1f));
        cageRestart=button("Restart",this::confirmRestart);
        cageTitleActions.addView(cageRestart,new LinearLayout.LayoutParams(0,-2,1f));page.addView(cageTitleActions);
        practiceMode=label("Local solo practice",14);page.addView(practiceMode);
        help=button("How to play",this::rules);page.addView(help);
        LinearLayout levels=new LinearLayout(this);
        lunar=button("Lunar · Beginner",()->propose("beginner"));solar=button("Solar · Easy",()->propose("easy"));
        levels.addView(lunar,new LinearLayout.LayoutParams(0,-2,1f));
        levels.addView(solar,new LinearLayout.LayoutParams(0,-2,1f));page.addView(levels);
        stellar=button("Stellar · Medium",()->propose("medium"));page.addView(stellar);
        galactic=button("Galactic · Hard",()->propose("hard"));page.addView(galactic);
        cosmic=button("Cosmic · Expert",()->propose("expert"));page.addView(cosmic);
        status=label("Restoring saved practice…",16);
        status.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);page.addView(status);
        reload=button("Reload saved practice",this::restore);page.addView(reload);
        target=label("",20);page.addView(target);
        boardScroll=new HorizontalScrollView(this);boardScroll.setFillViewport(true);
        android.widget.FrameLayout holder=new android.widget.FrameLayout(this);
        board=new GridLayout(this);board.setLayoutDirection(View.LAYOUT_DIRECTION_LTR);
        holder.addView(board,new android.widget.FrameLayout.LayoutParams(-2,-2,Gravity.TOP|Gravity.CENTER_HORIZONTAL));
        boardScroll.addView(holder,new android.widget.FrameLayout.LayoutParams(-2,-2));
        page.addView(boardScroll,new LinearLayout.LayoutParams(-1,-2));
        boardHint=label("Swipe the board sideways if needed, or select any editable square below.",14);
        boardHint.setVisibility(View.GONE);page.addView(boardHint);
        playControls=new LinearLayout(this);playControls.setOrientation(LinearLayout.VERTICAL);page.addView(playControls);
        selection=label("",16);selection.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE);playControls.addView(selection);
        chooseSquare=button("Select square",this::chooseSquare);playControls.addView(chooseSquare);
        keypad=new GridLayout(this);playControls.addView(keypad,new LinearLayout.LayoutParams(-1,-2));
        LinearLayout actions=new LinearLayout(this);
        clear=button("Clear",()->edit(null));undo=button("Undo",this::undo);
        actions.addView(clear,new LinearLayout.LayoutParams(0,-2,1f));
        actions.addView(undo,new LinearLayout.LayoutParams(0,-2,1f));playControls.addView(actions);
        restart=button("Restart this puzzle",this::confirmRestart);playControls.addView(restart);
        page.addView(cageCredit);
        NumericPracticeFamily initial=NumericPracticeFamily.MAGIC;
        if(state!=null&&"SUDOKU".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.SUDOKU;
        else if(state!=null&&"KNIGHT".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.KNIGHT;
        else if(state!=null&&"LATIN".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.LATIN;
        else if(state!=null&&"BINARY".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.BINARY;
        else if(state!=null&&"FUTOSHIKI".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.FUTOSHIKI;
        else if(state!=null&&"SKYSCRAPERS".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.SKYSCRAPERS;
        else if(state!=null&&"DOTS".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.DOTS;
        else if(state!=null&&"JIGSAW_SUDOKU".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.JIGSAW_SUDOKU;
        else if(state!=null&&"SUM_CAGES".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.SUM_CAGES;
        else if(state!=null&&"CAGE_MATH".equals(state.getString("practiceFamily")))initial=NumericPracticeFamily.CAGE_MATH;
        else if(state!=null){
            String saved=state.getString("practiceFamily");
            for(NumericPracticeFamily route:markFamilies.keySet())if(route.name().equals(saved)){initial=route;break;}
        }
        open(initial);
    }
    @Override protected void onSaveInstanceState(Bundle state){
        state.putString("practiceFamily",family.name());
        super.onSaveInstanceState(state);
    }
    private String name(NumericPracticeFamily value){
        return value.displayName(getResources().getConfiguration().getLocales().get(0));
    }
    private void open(NumericPracticeFamily next){
        if((next==NumericPracticeFamily.MINE&&!BuildConfig.INTERNAL_PUZZLE_PREVIEWS)||busy||(controller!=null&&family==next))return;
        family=next;familyTitle.setText(name(family));
        boolean cageRoute=family==NumericPracticeFamily.CAGE_MATH;
        practiceMode.setText(cageRoute?"Local solo practice · Untimed":"Local solo practice");
        cageCredit.setVisibility(cageRoute?View.VISIBLE:View.GONE);
        cageTitleActions.setVisibility(cageRoute?View.VISIBLE:View.GONE);help.setVisibility(cageRoute?View.GONE:View.VISIBLE);
        firstCageHelpPending=cageRoute&&!getPreferences(MODE_PRIVATE).getBoolean("cageMathHelpSeen",false);
        boardSize=0;board.removeAllViews();keypad.removeAllViews();
        boardScroll.scrollTo(0,0);
        // Keep the actual horizontal scrollbar visible when a Latin board
        // extends past the viewport. No miniature, clipped touch targets or
        // alternate hidden board are introduced.
        boardScroll.setScrollbarFadingEnabled(family!=NumericPracticeFamily.LATIN&&family!=NumericPracticeFamily.BINARY&&family!=NumericPracticeFamily.FUTOSHIKI&&family!=NumericPracticeFamily.SKYSCRAPERS&&family!=NumericPracticeFamily.DOTS&&family!=NumericPracticeFamily.JIGSAW_SUDOKU&&family!=NumericPracticeFamily.SUM_CAGES&&family!=NumericPracticeFamily.CAGE_MATH&&!family.usesMarkGrid());
        // Keep the everyday inputs reachable before a tall Binary or Futoshiki
        // board. The actual board remains normally scrollable in both axes.
        page.removeView(playControls);page.removeView(boardHint);
        int boardIndex=page.indexOfChild(boardScroll);
        boolean tallBoard=family==NumericPracticeFamily.BINARY||family==NumericPracticeFamily.FUTOSHIKI||family==NumericPracticeFamily.SKYSCRAPERS||family==NumericPracticeFamily.DOTS||family==NumericPracticeFamily.JIGSAW_SUDOKU||family==NumericPracticeFamily.SUM_CAGES||family.usesMarkGrid();
        page.addView(boardHint,boardIndex+(tallBoard?0:1));
        page.addView(playControls,boardIndex+(tallBoard?1:2));
        boardHint.setText(cageRoute?"Scroll sideways and down to see the entire board, or use Select square below.":tallBoard?"Scroll sideways and down to see the entire board, or use Select square above it.":
            "Swipe the board sideways if needed, or select any editable square below.");
        selected=-1;visible=null;
        NumericPracticeWire wire=new NumericPracticeWire(family,BuildConfig.INTERNAL_PUZZLE_PREVIEWS);
        controller=new NumericPracticeController(wire,NumericPracticeAtomicFile.openPrivate(getNoBackupFilesDir(),wire));
        restore();
    }
    private int dp(int n){return Math.round(n*getResources().getDisplayMetrics().density);}
    private TextView label(String text,int size){
        TextView view=new TextView(this);view.setText(text);view.setTextSize(size);view.setTextColor(LIGHT);
        view.setPadding(0,dp(5),0,dp(5));return view;
    }
    private Button button(String text,Runnable action){
        Button b=new Button(this);b.setText(text);b.setAllCaps(false);b.setGravity(Gravity.CENTER);
        b.setMinHeight(dp(48));b.setMinWidth(0);b.setMinimumWidth(0);
        // Deliberately no app haptic or sound feedback on this local scaffold.
        b.setSoundEffectsEnabled(false);b.setHapticFeedbackEnabled(false);
        b.setOnClickListener(v->action.run());return b;
    }
    private void rules(){
        new AlertDialog.Builder(this).setTitle("How to play")
            .setMessage(family==NumericPracticeFamily.NONOGRAM?
                "Each row and column has run clues: contiguous filled squares in the shown order, separated by at least one empty square. Select a square, then Fill or Cross. Clear removes your mark. A cross is optional for a solved board. Scroll both ways to see all clues.":
                family==NumericPracticeFamily.QUEENS?
                "Place queens so that exactly one is in every row and column, with no queens attacking diagonally. Fixed queens cannot move. Select a square, then Queen or Cross. The engine checks conflicts and completion.":
                family==NumericPracticeFamily.LIGHT_UP?
                "Place lamps in white squares to light every white square. Lamps shine in straight lines until a wall and may not light one another. Numbered walls require that many adjacent lamps. Select a white square, then Lamp or Cross. Lit squares and conflicts come from the puzzle engine.":
                family==NumericPracticeFamily.LONE_NUMBERS?
                "Shade squares so no number repeats among unshaded squares in any row or column. Shaded squares cannot touch side by side, and unshaded squares must remain connected. Select a square, then Shade or Keep; Clear removes a mark.":
                family==NumericPracticeFamily.MINE?
                "Mark every hidden mine. Each numbered clue counts mines among its eight neighbours. Select an open cell, then Mine or Cross; Clear removes a mark. All clues remain fixed.":
                family==NumericPracticeFamily.SUDOKU?
                "Fill each row, column and 3×3 box with the numbers 1 through 9 exactly once. Scroll across the board if needed, or use Select square. Select a square, then a number. Clues cannot be changed. A marked cell means a rule conflict, not a comparison with a hidden answer.":
                family==NumericPracticeFamily.CAGE_MATH?
                "Fill every row and column with each number from 1 through the board size. Use the indicated arithmetic operation in each dashed cage to reach its target; subtraction and division use the larger number first. A single-cell clue gives that digit. Select a square, then a number. Locked clues stay fixed. This is untimed practice. Check reports the number of wrong entries, not their positions. You may keep them or confirm removal (zero seconds). Marked cells are actual rule conflicts. Scroll both ways or use Select square.":
                family==NumericPracticeFamily.SUM_CAGES?
                "Fill every row, column and solid-outlined box with each number from 1 through the board size. The dashed cages have sum clues in the upper-left square; use distinct digits in each cage to reach its total. Select a square, then a number. Locked clues stay fixed. Scroll both ways or use Select square.":
                family==NumericPracticeFamily.JIGSAW_SUDOKU?
                "Fill each row, column and thickly outlined irregular region with the numbers 1 through the board size exactly once. Region boundaries are visible even without their colours. Select a square, then a number. Locked clues stay fixed. Scroll both ways or use Select square.":
                family==NumericPracticeFamily.BINARY?
                "Fill every row and column with equal numbers of 0s and 1s, never three identical symbols in a row. Completed rows and completed columns must each be distinct. Zero is a symbol; Clear makes a square empty. Locked clues stay fixed. Scroll sideways and down, or use Select square. Marked cells show actual rule conflicts.":
                family==NumericPracticeFamily.FUTOSHIKI?
                "Fill every row and column with the numbers 1 through the board size exactly once. Follow every sign between adjacent squares: the point faces the smaller number, horizontally or vertically. Select a square, then a number. Clues stay fixed. Marked cells show actual rule conflicts. Scroll both ways or use Select square.":
                family==NumericPracticeFamily.DOTS?
                "Fill every row and column with 1 through the board size exactly once. A hollow dot means consecutive numbers; a filled dot means one number is double the other. No dot means neither relation. The pair 1 and 2 always uses a hollow dot. Select a square, then a number. Scroll both ways or use Select square.":
                family==NumericPracticeFamily.SKYSCRAPERS?
                "Fill each row and column with the numbers 1 through the board size exactly once. A taller tower hides shorter towers behind it. Each outside clue counts the towers visible looking inward from that edge; a blank edge has no clue. Select a square, then a height. Scroll both ways or use Select square.":
                family==NumericPracticeFamily.LATIN?
                "Fill every row and column with the numbers 1 through the board size exactly once. Scroll across the board if needed, or use Select square. Select a square, then a number. Clues stay fixed. Marked cells are actual row or column conflicts, not comparisons with a hidden answer.":
                family==NumericPracticeFamily.KNIGHT?
                "Fill the board with every number once. Consecutive numbers must be a knight’s move apart: two squares in one direction and one perpendicular. Select a square, then a number. Already placed numbers are marked Used; locked clues stay fixed. A marked cell means a rule conflict, not a comparison with a hidden answer.":
                "Fill the empty squares using every number once. Each row, column and both long diagonals must sum to the displayed target. Select a square, then a number. Clues cannot be changed. A marked cell means a rule conflict, not a comparison with a hidden answer.")
            .setPositiveButton("Done",null).show();
    }
    private void addGridButton(GridLayout grid,Button b,int index,int columns,boolean fixedWidth,int[] regions){
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(index/columns,1),
            fixedWidth?GridLayout.spec(index%columns,1):GridLayout.spec(index%columns,1,1f));
        p.width=fixedWidth?dp(52):0;p.height=dp(56);p.setMargins(dp(regions!=null&&index%columns>0&&regions[index]!=regions[index-1]?7:2),
            dp(regions!=null&&index>=columns&&regions[index]!=regions[index-columns]?7:2),dp(2),dp(2));
        b.setPadding(dp(1),0,dp(1),0);b.setTextSize(14);grid.addView(b,p);
    }
    private void addAdjacentCell(Button cell,int index,int size){
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(2*(index/size),1),GridLayout.spec(2*(index%size),1));
        p.width=dp(52);p.height=dp(56);p.setMargins(dp(2),dp(2),dp(2),dp(2));
        cell.setPadding(dp(1),0,dp(1),0);cell.setTextSize(14);board.addView(cell,p);
    }
    private TextView addAdjacentSign(int row,int column,boolean horizontal){
        TextView sign=new TextView(this);
        sign.setGravity(Gravity.CENTER);sign.setTextColor(ACCENT);sign.setIncludeFontPadding(false);
        // Signs are graphical geometry; the full spoken relation is on each adjacent square.
        sign.setTextSize(android.util.TypedValue.COMPLEX_UNIT_DIP,18);
        sign.setTextDirection(View.TEXT_DIRECTION_LTR);
        sign.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(row,1),GridLayout.spec(column,1));
        p.width=dp(horizontal?24:52);p.height=dp(horizontal?56:24);p.setGravity(Gravity.CENTER);board.addView(sign,p);
        return sign;
    }
    private void updateFutoshikiSigns(NumericPracticeWire.Board model){
        if(family!=NumericPracticeFamily.FUTOSHIKI)return;
        // Same-size new boards must replace every previous clue, including empty gaps.
        for(TextView sign:horizontalSigns)if(sign!=null)sign.setText("");
        for(TextView sign:verticalSigns)if(sign!=null)sign.setText("");
        for(NumericPracticeWire.Inequality clue:model.inequalities()){
            TextView sign=clue.horizontal(model.size)?horizontalSigns[clue.first()]:verticalSigns[clue.first()];
            sign.setText(clue.glyph(model.size));
        }
    }
    private void updateDots(NumericPracticeWire.Board model){
        if(family!=NumericPracticeFamily.DOTS)return;
        int[] layout=model.dotLayout();
        for(int i=0;i<layout.length;i++){
            if(horizontalSigns[i]!=null)horizontalSigns[i].setText(dotGlyph(layout[i]%3));
            if(verticalSigns[i]!=null)verticalSigns[i].setText(dotGlyph(layout[i]/3));
        }
    }
    private String dotGlyph(int code){return code==1?"○":code==2?"●":"";}
    private TextView addSightlineClue(int row,int column,boolean horizontalEdge){
        TextView clue=new TextView(this);clue.setGravity(Gravity.CENTER);
        clue.setTextColor(ACCENT);clue.setTextSize(16);
        clue.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(row,1),GridLayout.spec(column,1));
        p.width=dp(horizontalEdge?28:52);p.height=dp(horizontalEdge?56:28);
        board.addView(clue,p);return clue;
    }
    private void updateSightlineClues(NumericPracticeWire.Board model){
        if(family!=NumericPracticeFamily.SKYSCRAPERS)return;
        int[][] row=model.rowClues(),column=model.columnClues();
        for(int i=0;i<model.size;i++){
            int[] values={row[i][0],row[i][1],column[i][0],column[i][1]};
            for(int side=0;side<4;side++)skyClues[side][i].setText(values[side]==0?"":Integer.toString(values[side]));
        }
    }
    private TextView addRunClue(int row,int column,boolean rowClue,int size){
        TextView clue=new TextView(this);clue.setGravity(Gravity.CENTER);
        clue.setTextColor(ACCENT);clue.setTextSize(13);clue.setIncludeFontPadding(false);
        clue.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
        GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(row,1),GridLayout.spec(column,1));
        p.width=dp(rowClue?Math.max(80,16+size*8):52);p.height=dp(rowClue?56:Math.max(56,16+((size+1)/2)*20));
        board.addView(clue,p);return clue;
    }
    private String visibleRuns(int[] runs,String separator){
        if(runs.length==0)return "—";
        StringBuilder text=new StringBuilder();
        for(int n:runs){if(text.length()>0)text.append(separator);text.append(n);}
        return text.toString();
    }
    private void updateMarkClues(NumericPracticeWire.Board model){
        if(family!=NumericPracticeFamily.NONOGRAM)return;
        int[][] rows=model.rowClues(),cols=model.columnClues();
        for(int i=0;i<model.size;i++){
            markRows[i].setText(visibleRuns(rows[i]," "));
            markColumns[i].setText(visibleRuns(cols[i],"\n"));
        }
    }
    private String markAction(int value){
        if(family==NumericPracticeFamily.QUEENS)return value==1?"Queen":"Cross";
        if(family==NumericPracticeFamily.LIGHT_UP)return value==1?"Lamp":"Cross";
        if(family==NumericPracticeFamily.LONE_NUMBERS)return value==1?"Shade":"Keep";
        if(family==NumericPracticeFamily.MINE)return value==1?"Mine":"Cross";
        return value==1?"Fill":"Cross";
    }
    private String markValue(NumericPracticeWire.Board model,int cell,Integer input){
        int[] layout=model.markLayout();
        if(family==NumericPracticeFamily.MINE&&layout[cell]>=0)return String.valueOf(layout[cell]);
        if(family==NumericPracticeFamily.LIGHT_UP&&layout[cell]!=-1)return layout[cell]==-2?"■":String.valueOf(layout[cell]);
        if(family==NumericPracticeFamily.LONE_NUMBERS)return layout[cell]+(input==null?"":input==1?" ▪":" ○");
        if(input==null)return family==NumericPracticeFamily.LIGHT_UP&&NumericPracticeWire.contains(model.litCells(),cell)?"☼":"·";
        if(input==0)return "×";
        if(family==NumericPracticeFamily.QUEENS)return "♛";
        if(family==NumericPracticeFamily.LIGHT_UP)return "●";
        if(family==NumericPracticeFamily.MINE)return "✹";
        return "■";
    }
    private void ensureGeometry(NumericPracticeWire.Board model){
        int size=model.size;
        if(boardSize==size)return;
        boardSize=size;selected=-1;board.removeAllViews();keypad.removeAllViews();
        boolean adjacent=family==NumericPracticeFamily.FUTOSHIKI||family==NumericPracticeFamily.DOTS;
        boolean sightlines=family==NumericPracticeFamily.SKYSCRAPERS;
        boolean runs=family==NumericPracticeFamily.NONOGRAM;
        board.setColumnCount(adjacent?2*size-1:sightlines?size+2:runs?size+1:size);board.setRowCount(adjacent?2*size-1:sightlines?size+2:runs?size+1:size);
        markRows=new TextView[runs?size:0];markColumns=new TextView[runs?size:0];
        if(runs)for(int i=0;i<size;i++){markRows[i]=addRunClue(i+1,0,true,size);markColumns[i]=addRunClue(0,i+1,false,size);}
        skyClues=new TextView[sightlines?4:0][size];
        if(sightlines)for(int i=0;i<size;i++){
            skyClues[0][i]=addSightlineClue(i+1,0,true);
            skyClues[1][i]=addSightlineClue(i+1,size+1,true);
            skyClues[2][i]=addSightlineClue(0,i+1,false);
            skyClues[3][i]=addSightlineClue(size+1,i+1,false);
        }
        horizontalSigns=new TextView[adjacent?size*size:0];verticalSigns=new TextView[adjacent?size*size:0];
        int keyColumns=family.usesZero()?2:family==NumericPracticeFamily.SUDOKU?3:4,keyCount=model.symbols().length;
        keypad.setColumnCount(keyColumns);keypad.setRowCount((keyCount+keyColumns-1)/keyColumns);
        cells=new Button[size*size];numbers=new Button[keyCount];int[] regions=model.regions();
        for(int i=0;i<cells.length;i++){
            final int index=i;
            cells[i]=button("·",()->select(index));
            if(adjacent){
                addAdjacentCell(cells[i],i,size);
                if(i%size<size-1)horizontalSigns[i]=addAdjacentSign(2*(i/size),2*(i%size)+1,true);
                if(i/size<size-1)verticalSigns[i]=addAdjacentSign(2*(i/size)+1,2*(i%size),false);
            }else if(sightlines||runs){
                GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(i/size+1,1),GridLayout.spec(i%size+1,1));
                p.width=dp(52);p.height=dp(56);p.setMargins(dp(2),dp(2),dp(2),dp(2));
                cells[i].setPadding(dp(1),0,dp(1),0);cells[i].setTextSize(14);board.addView(cells[i],p);
            }else if(family==NumericPracticeFamily.JIGSAW_SUDOKU||family==NumericPracticeFamily.SUM_CAGES||family==NumericPracticeFamily.CAGE_MATH){
                GridLayout.LayoutParams p=new GridLayout.LayoutParams(GridLayout.spec(i/size,1),GridLayout.spec(i%size,1));
                p.width=dp(52);p.height=dp(56);p.setMargins(0,0,0,0);
                cells[i].setPadding(dp(3),(family==NumericPracticeFamily.SUM_CAGES||family==NumericPracticeFamily.CAGE_MATH)?dp(12):0,dp(3),0);
                cells[i].setTextSize(14);board.addView(cells[i],p);
            }else addGridButton(board,cells[i],i,size,true,regions);
        }
        for(int i=0;i<numbers.length;i++){
            final int index=i;
            numbers[i]=button("",()->enter(index));addGridButton(keypad,numbers[i],i,keyColumns,false,null);
        }
    }
    private void chooseSquare(){
        if(busy||visible==null||visible.session==null||visible.session.board.solved)return;
        java.util.ArrayList<Integer> editable=new java.util.ArrayList<>();
        java.util.ArrayList<String> labels=new java.util.ArrayList<>();
        Integer[] entries=visible.session.entries();int[] regions=visible.session.board.regions();
        for(int i=0;i<entries.length;i++)if(visible.canEdit(i)){
            editable.add(i);labels.add("Row "+(i/boardSize+1)+", column "+(i%boardSize+1)+", "+
                (entries[i]==null?"blank":family.usesMarkGrid()?markAction(entries[i]):entries[i])+regionLabel(regions,i)+visible.session.board.inequalityRelations(i)+visible.session.board.sightlineRelations(i)+visible.session.board.dotRelations(i)+visible.session.board.cageRelations(i)+visible.session.board.markRelations(i));
        }
        if(editable.isEmpty())return;
        new AlertDialog.Builder(this).setTitle("Select a square")
            .setItems(labels.toArray(new String[0]),(dialog,index)->select(editable.get(index)))
            .setNegativeButton("Cancel",null).show();
    }
    private String regionLabel(int[] regions,int cell){
        return regions==null?"":(family==NumericPracticeFamily.JIGSAW_SUDOKU?", region ":", box ")+(regions[cell]+1);
    }
    private void select(int index){
        if(!busy&&visible!=null&&visible.canEdit(index)){selected=index;render();}
    }
    private void enter(int index){
        if(!busy&&visible!=null&&visible.session!=null&&index>=0&&index<numbers.length)
            edit(visible.session.board.symbols()[index]);
    }
    private void edit(Integer value){
        if(busy||visible==null||!visible.canEdit(selected))return;
        int index=selected;run("Checking…",false,()->controller.edit(index,value));
    }
    private void undo(){
        if(!busy&&visible!=null&&visible.canUndo())run("Undoing…",false,controller::undo);
    }
    private void confirmRestart(){
        if(busy||visible==null||!visible.canRestart())return;
        new AlertDialog.Builder(this).setTitle("Restart this puzzle?")
            .setMessage("Clear all your entries from this board. The same puzzle and its clues will remain.")
            .setNegativeButton("Keep playing",null)
            .setPositiveButton("Restart",(dialog,which)->{
                if(!busy&&visible!=null&&visible.canRestart())run("Restarting…",true,()->controller.restart(true));
            }).show();
    }
    private void previewCheck(){
        if(busy||family!=NumericPracticeFamily.CAGE_MATH||visible==null||visible.session==null)return;
        final NumericPracticeController captured=controller;
        busy=true;status.setText("Checking your entries…");render();
        ENGINE.execute(()->{
            NumericPracticeController.CheckReport report=null;
            try{report=captured.previewCheck();}catch(Exception|LinkageError unavailable){/* fail closed */}
            final NumericPracticeController.CheckReport preview=report;
            final NumericPracticeController.ViewState next=captured.snapshot();
            runOnUiThread(()->{
                if(isDestroyed()||isFinishing()||captured!=controller)return;
                visible=next;busy=false;status.setText(preview==null?"Could not check these entries. Reload saved practice if it changed.":summary());render();
                if(preview==null)return;
                AlertDialog.Builder dialog=new AlertDialog.Builder(this).setTitle("Check")
                    .setMessage(preview.wrongCount==0?"No wrong entries. Cost: 0 seconds (untimed practice).":
                        preview.wrongCount+" wrong "+(preview.wrongCount==1?"entry":"entries")+". Cost: 0 seconds (untimed practice). Choose whether to keep them or remove them as one undoable action.");
                if(preview.wrongCount==0){dialog.setPositiveButton("Done",null);}
                else{
                    dialog.setNegativeButton("Keep",null);
                    dialog.setPositiveButton("Remove",(d,which)->{
                        if(!busy&&captured==controller&&family==NumericPracticeFamily.CAGE_MATH)
                            run("Removing wrong entries…",false,()->captured.removeChecked(preview,true));
                    });
                }
                dialog.show();
            });
        });
    }
    private void restore(){
        if(busy)return;selected=-1;visible=null;run("Restoring saved practice…",true,controller::reload);
    }
    private void propose(String band){
        if(busy||visible==null||!visible.canStart()||!family.supports(band))return;
        if(!visible.needsReplacementConfirmation()){start(band,false);return;}
        boolean damaged=visible.status==NumericPracticeController.Status.MALFORMED;
        new AlertDialog.Builder(this).setTitle(damaged?"Replace damaged practice?":"Start a new puzzle?")
            .setMessage(damaged?"The saved local practice cannot be opened. Replace it only after a new board is validated and saved.":
                "Your current "+name(family)+" practice will be replaced only after a new board is validated and saved.")
            .setNegativeButton("Keep current",null)
            .setPositiveButton(damaged?"Replace practice":"Start new",(dialog,which)->start(band,true)).show();
    }
    private void start(String band,boolean confirmed){
        if(busy||visible==null||!visible.canStart()||!family.supports(band))return;
        String seed=Long.toUnsignedString(random.nextLong());
        run("Preparing your puzzle…",true,()->controller.startNew(band,seed,confirmed));
    }
    private interface Work { NumericPracticeController.ViewState execute() throws Exception; }
    private void run(String message,boolean resetSelection,Work work){
        busy=true;status.setText(message);render();
        ENGINE.execute(()->{
            NumericPracticeController.ViewState result;boolean failed=false;
            try{result=work.execute();}
            catch(Exception|LinkageError unavailable){failed=true;result=controller.snapshot();}
            final NumericPracticeController.ViewState next=result;final boolean problem=failed;
            runOnUiThread(()->{
                if(isDestroyed()||isFinishing())return;
                visible=next;busy=false;
                if(resetSelection||!visible.canEdit(selected))selected=-1;
                status.setText(problem?(visible.status==NumericPracticeController.Status.NEEDS_RELOAD?
                    "Saved practice unavailable or uncertain. Reload before editing.":
                    "Could not complete that action. Your saved practice is unchanged."):summary());
                render();
                if(firstCageHelpPending&&family==NumericPracticeFamily.CAGE_MATH){
                    firstCageHelpPending=false;
                    getPreferences(MODE_PRIVATE).edit().putBoolean("cageMathHelpSeen",true).apply();rules();
                }
            });
        });
    }
    private String summary(){
        switch(visible.status){
            case MISSING:return "Choose a difficulty to start.";
            case MALFORMED:return "Saved practice is damaged. Choose a difficulty to replace it, or reload.";
            case NEEDS_RELOAD:return "Reload saved practice before editing.";
            case PLAYABLE:return visible.session.board.solved?"Solved!":
                (visible.session.board.conflicts().length>0?"Rule conflict in cells marked !. ":"")+(family.usesMarkGrid()?"Select a square, then a mark.":"Select a square, then a number.");
            default:return "";
        }
    }
    /** A true grid: the outline follows each region, without uneven cell margins. */
    private static final class JigsawCellDrawable extends android.graphics.drawable.Drawable {
        private final android.graphics.Paint paint=new android.graphics.Paint();
        private final boolean left,right,top,bottom;
        private final int fill,thin,thick;
        private static final int[] PALETTE={0xff20344a,0xff353043,0xff20403f,0xff3c3027,
            0xff283c2c,0xff3d2636,0xff28374d,0xff353c24};
        JigsawCellDrawable(int[] regions,int size,int index,boolean chosen,int thin,int thick){
            int region=regions[index],row=index/size,col=index%size;
            left=col==0||regions[index-1]!=region;right=col==size-1||regions[index+1]!=region;
            top=row==0||regions[index-size]!=region;bottom=row==size-1||regions[index+size]!=region;
            fill=chosen?0xff4b3840:PALETTE[region];this.thin=thin;this.thick=thick;
        }
        @Override public void draw(android.graphics.Canvas canvas){
            android.graphics.Rect b=getBounds();paint.setColor(fill);canvas.drawRect(b,paint);
            paint.setColor(0xff778694);
            canvas.drawRect(b.left,b.top,b.left+thin,b.bottom,paint);
            canvas.drawRect(b.right-thin,b.top,b.right,b.bottom,paint);
            canvas.drawRect(b.left,b.top,b.right,b.top+thin,paint);
            canvas.drawRect(b.left,b.bottom-thin,b.right,b.bottom,paint);
            paint.setColor(0xffdde4ee);
            if(left)canvas.drawRect(b.left,b.top,b.left+thick,b.bottom,paint);
            if(right)canvas.drawRect(b.right-thick,b.top,b.right,b.bottom,paint);
            if(top)canvas.drawRect(b.left,b.top,b.right,b.top+thick,paint);
            if(bottom)canvas.drawRect(b.left,b.bottom-thick,b.right,b.bottom,paint);
        }
        @Override public void setAlpha(int alpha){paint.setAlpha(alpha);}
        @Override public void setColorFilter(android.graphics.ColorFilter filter){paint.setColorFilter(filter);}
        @Override public int getOpacity(){return android.graphics.PixelFormat.OPAQUE;}
    }
    /** Solid box strokes and dashed cage strokes are independent public clues. */
    private static final class SumCageCellDrawable extends android.graphics.drawable.Drawable {
        private final android.graphics.Paint paint=new android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG);
        private final boolean boxL,boxR,boxT,boxB,cageL,cageR,cageT,cageB;
        private final int fill,thin,thick,inset,step,textSize;
        private final String clue;
        SumCageCellDrawable(int[] regions,int[] cageAt,NumericPracticeWire.SumCage[] cages,int size,int i,
                            boolean chosen,int thin,int thick,int inset,int step,int textSize){
            int region=regions==null?-1:regions[i],id=cageAt[i],row=i/size,col=i%size;
            boxL=regions!=null&&(col==0||regions[i-1]!=region);boxR=regions!=null&&(col==size-1||regions[i+1]!=region);
            boxT=regions!=null&&(row==0||regions[i-size]!=region);boxB=regions!=null&&(row==size-1||regions[i+size]!=region);
            cageL=col==0||cageAt[i-1]!=id;cageR=col==size-1||cageAt[i+1]!=id;
            cageT=row==0||cageAt[i-size]!=id;cageB=row==size-1||cageAt[i+size]!=id;
            fill=chosen?0xff4b3840:0xff26374b;
            clue=cages[id].anchor()==i?(regions==null?cages[id].glyph():Integer.toString(cages[id].target)):"";
            this.thin=thin;this.thick=thick;this.inset=inset;this.step=step;this.textSize=textSize;
        }
        @Override public void draw(android.graphics.Canvas canvas){
            android.graphics.Rect b=getBounds();paint.setPathEffect(null);paint.setStyle(android.graphics.Paint.Style.FILL);
            paint.setColor(fill);canvas.drawRect(b,paint);paint.setColor(0xff778694);
            canvas.drawRect(b.left,b.top,b.left+thin,b.bottom,paint);
            canvas.drawRect(b.right-thin,b.top,b.right,b.bottom,paint);
            canvas.drawRect(b.left,b.top,b.right,b.top+thin,paint);
            canvas.drawRect(b.left,b.bottom-thin,b.right,b.bottom,paint);
            paint.setColor(0xffdde4ee);
            if(boxL)canvas.drawRect(b.left,b.top,b.left+thick,b.bottom,paint);
            if(boxR)canvas.drawRect(b.right-thick,b.top,b.right,b.bottom,paint);
            if(boxT)canvas.drawRect(b.left,b.top,b.right,b.top+thick,paint);
            if(boxB)canvas.drawRect(b.left,b.bottom-thick,b.right,b.bottom,paint);
            paint.setColor(0xffffc980);paint.setStrokeWidth(thin*2);
            paint.setPathEffect(new android.graphics.DashPathEffect(new float[]{step,step},0));
            if(cageL)canvas.drawLine(b.left+inset,b.top,b.left+inset,b.bottom,paint);
            if(cageR)canvas.drawLine(b.right-inset,b.top,b.right-inset,b.bottom,paint);
            if(cageT)canvas.drawLine(b.left,b.top+inset,b.right,b.top+inset,paint);
            if(cageB)canvas.drawLine(b.left,b.bottom-inset,b.right,b.bottom-inset,paint);
            paint.setPathEffect(null);paint.setTextSize(textSize);
            if(!clue.isEmpty())canvas.drawText(clue,b.left+inset+thin*3,b.top+inset+textSize,paint);
        }
        @Override public void setAlpha(int alpha){paint.setAlpha(alpha);}
        @Override public void setColorFilter(android.graphics.ColorFilter filter){paint.setColorFilter(filter);}
        @Override public int getOpacity(){return android.graphics.PixelFormat.OPAQUE;}
    }
    private void render(){
        boolean enabled=!busy&&visible!=null&&visible.canStart();
        lunar.setVisibility(family.supports("beginner")?View.VISIBLE:View.GONE);lunar.setEnabled(enabled);solar.setVisibility(family.supports("easy")?View.VISIBLE:View.GONE);solar.setEnabled(enabled);
        stellar.setVisibility(family.supports("medium")?View.VISIBLE:View.GONE);stellar.setEnabled(enabled);
        galactic.setVisibility(family.supports("hard")?View.VISIBLE:View.GONE);galactic.setEnabled(enabled);
        cosmic.setVisibility(family.supports("expert")?View.VISIBLE:View.GONE);cosmic.setEnabled(enabled);
        for(java.util.Map.Entry<NumericPracticeFamily,Button> item:markFamilies.entrySet()){
            boolean chosen=item.getKey()==family;item.getValue().setEnabled(!busy&&!chosen);item.getValue().setSelected(chosen);
            item.getValue().setContentDescription(name(item.getKey())+(chosen?", selected":""));
        }
        magic.setEnabled(!busy&&family!=NumericPracticeFamily.MAGIC);sudoku.setEnabled(!busy&&family!=NumericPracticeFamily.SUDOKU);
        magic.setSelected(family==NumericPracticeFamily.MAGIC);sudoku.setSelected(family==NumericPracticeFamily.SUDOKU);
        knight.setEnabled(!busy&&family!=NumericPracticeFamily.KNIGHT);knight.setSelected(family==NumericPracticeFamily.KNIGHT);
        latin.setEnabled(!busy&&family!=NumericPracticeFamily.LATIN);latin.setSelected(family==NumericPracticeFamily.LATIN);
        binary.setEnabled(!busy&&family!=NumericPracticeFamily.BINARY);binary.setSelected(family==NumericPracticeFamily.BINARY);
        futoshiki.setEnabled(!busy&&family!=NumericPracticeFamily.FUTOSHIKI);futoshiki.setSelected(family==NumericPracticeFamily.FUTOSHIKI);
        skyscrapers.setEnabled(!busy&&family!=NumericPracticeFamily.SKYSCRAPERS);skyscrapers.setSelected(family==NumericPracticeFamily.SKYSCRAPERS);
        dots.setEnabled(!busy&&family!=NumericPracticeFamily.DOTS);dots.setSelected(family==NumericPracticeFamily.DOTS);
        jigsaw.setEnabled(!busy&&family!=NumericPracticeFamily.JIGSAW_SUDOKU);jigsaw.setSelected(family==NumericPracticeFamily.JIGSAW_SUDOKU);
        sumCages.setEnabled(!busy&&family!=NumericPracticeFamily.SUM_CAGES);sumCages.setSelected(family==NumericPracticeFamily.SUM_CAGES);
        sumCages.setContentDescription(name(NumericPracticeFamily.SUM_CAGES)+(family==NumericPracticeFamily.SUM_CAGES?", selected":""));
        cageMath.setEnabled(!busy&&family!=NumericPracticeFamily.CAGE_MATH);cageMath.setSelected(family==NumericPracticeFamily.CAGE_MATH);
        cageMath.setContentDescription(name(NumericPracticeFamily.CAGE_MATH)+(family==NumericPracticeFamily.CAGE_MATH?", selected":""));
        jigsaw.setContentDescription(name(NumericPracticeFamily.JIGSAW_SUDOKU)+(family==NumericPracticeFamily.JIGSAW_SUDOKU?", selected":""));
        dots.setContentDescription(name(NumericPracticeFamily.DOTS)+(family==NumericPracticeFamily.DOTS?", selected":""));
        skyscrapers.setContentDescription(name(NumericPracticeFamily.SKYSCRAPERS)+(family==NumericPracticeFamily.SKYSCRAPERS?", selected":""));
        futoshiki.setContentDescription(name(NumericPracticeFamily.FUTOSHIKI)+(family==NumericPracticeFamily.FUTOSHIKI?", selected":""));
        binary.setContentDescription(name(NumericPracticeFamily.BINARY)+(family==NumericPracticeFamily.BINARY?", selected":""));
        latin.setContentDescription(name(NumericPracticeFamily.LATIN)+(family==NumericPracticeFamily.LATIN?", selected":""));
        knight.setContentDescription(name(NumericPracticeFamily.KNIGHT)+(family==NumericPracticeFamily.KNIGHT?", selected":""));
        magic.setContentDescription("Magic Square"+(family==NumericPracticeFamily.MAGIC?", selected":""));
        sudoku.setContentDescription(name(NumericPracticeFamily.SUDOKU)+(family==NumericPracticeFamily.SUDOKU?", selected":""));
        reload.setVisibility(visible==null||visible.status!=NumericPracticeController.Status.PLAYABLE?View.VISIBLE:View.GONE);
        reload.setEnabled(!busy);
        boolean hasBoard=visible!=null&&visible.session!=null;
        boardScroll.setVisibility(hasBoard?View.VISIBLE:View.GONE);keypad.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        boardHint.setVisibility(hasBoard&&(family==NumericPracticeFamily.LATIN||family==NumericPracticeFamily.BINARY||family==NumericPracticeFamily.FUTOSHIKI||family==NumericPracticeFamily.SKYSCRAPERS||family==NumericPracticeFamily.DOTS||family==NumericPracticeFamily.JIGSAW_SUDOKU||family==NumericPracticeFamily.SUM_CAGES||family==NumericPracticeFamily.CAGE_MATH||family.usesMarkGrid())?View.VISIBLE:View.GONE);
        target.setVisibility(hasBoard?View.VISIBLE:View.GONE);selection.setVisibility(hasBoard?View.VISIBLE:View.GONE);chooseSquare.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        clear.setVisibility(hasBoard?View.VISIBLE:View.GONE);undo.setVisibility(hasBoard?View.VISIBLE:View.GONE);
        boolean cageRoute=family==NumericPracticeFamily.CAGE_MATH;
        restart.setVisibility(hasBoard&&!cageRoute?View.VISIBLE:View.GONE);
        cageRestart.setEnabled(hasBoard&&!busy&&visible.canRestart());
        check.setVisibility(hasBoard&&cageRoute?View.VISIBLE:View.GONE);check.setEnabled(hasBoard&&cageRoute&&!busy);
        if(!hasBoard)return;
        NumericPracticeSession session=visible.session;ensureGeometry(session.board);updateFutoshikiSigns(session.board);updateSightlineClues(session.board);updateDots(session.board);updateMarkClues(session.board);
        target.setText((session.board.target==null?boardSize+" × "+boardSize+" · ":("Target "+session.board.target+" · "))+(family.usesMarkGrid()?"":visible.filled()+"/"+(boardSize*boardSize)+" filled · ")+
            ("beginner".equals(session.board.band)?"Lunar":"easy".equals(session.board.band)?"Solar":"medium".equals(session.board.band)?"Stellar":"hard".equals(session.board.band)?"Galactic":"Cosmic"));
        selection.setText(session.board.solved?"Puzzle complete":selected<0?((family==NumericPracticeFamily.BINARY||family==NumericPracticeFamily.FUTOSHIKI||family==NumericPracticeFamily.SKYSCRAPERS||family==NumericPracticeFamily.DOTS||family==NumericPracticeFamily.JIGSAW_SUDOKU||family==NumericPracticeFamily.SUM_CAGES||family.usesMarkGrid())?"Select a square below, or use Select square.":"Select a square above."):
            "Selected: row "+(selected/boardSize+1)+", column "+(selected%boardSize+1));
        Integer[] givens=session.board.givens(),entries=session.entries();
        int[] conflicts=session.board.conflicts(),symbols=session.board.symbols(),regions=session.board.regions(),cageAt=session.board.cageAt();
        NumericPracticeWire.SumCage[] cages=session.board.cages();
        for(int i=0;i<cells.length;i++){
            boolean given=givens[i]!=null,conflict=NumericPracticeWire.contains(conflicts,i),chosen=selected==i;
            String value=family.usesMarkGrid()?markValue(session.board,i,entries[i]):entries[i]==null?"·":entries[i].toString();
            cells[i].setText((chosen?"["+value+"]":value)+(conflict?" !":"")+(given?"\nClue":""));
            cells[i].setSelected(chosen);cells[i].setEnabled(enabled&&visible.canEdit(i));
            cells[i].setTextColor(conflict?CONFLICT:chosen?ACCENT:LIGHT);
            if(family.usesMarkGrid()){
                int color=0xff324259;
                if(family==NumericPracticeFamily.LIGHT_UP){
                    int[] layout=session.board.markLayout();
                    if(layout[i]!=-1)color=0xff20232a;
                    else if(NumericPracticeWire.contains(session.board.litCells(),i))color=0xff7b6236;
                }else if(family==NumericPracticeFamily.MINE){
                    if(session.board.markLayout()[i]>=0)color=0xff20232a;
                    else if(entries[i]!=null&&entries[i]==1)color=0xff98604e;
                }else if(entries[i]!=null&&entries[i]==1)color=0xff536d91;
                android.graphics.drawable.GradientDrawable background=new android.graphics.drawable.GradientDrawable();
                background.setColor(color);background.setCornerRadius(dp(4));background.setStroke(dp(chosen||conflict?3:1),conflict?CONFLICT:chosen?ACCENT:0xff7386a0);
                cells[i].setBackground(background);
            }
            if(family==NumericPracticeFamily.JIGSAW_SUDOKU)
                cells[i].setBackground(new JigsawCellDrawable(regions,boardSize,i,chosen,dp(1),dp(3)));
            if(family==NumericPracticeFamily.SUM_CAGES||family==NumericPracticeFamily.CAGE_MATH)
                cells[i].setBackground(new SumCageCellDrawable(regions,cageAt,cages,boardSize,i,chosen,dp(1),dp(3),dp(4),dp(3),dp(11)));
            cells[i].setContentDescription("Row "+(i/boardSize+1)+", column "+(i%boardSize+1)+", "+
                (given&&family==NumericPracticeFamily.MINE?"numbered clue":given&&family==NumericPracticeFamily.LIGHT_UP?"wall":entries[i]==null?"blank":family.usesMarkGrid()?markAction(entries[i]):value)+regionLabel(regions,i)+(given?", locked clue":"")+(conflict?", conflict":"")+(chosen?", selected":"")+session.board.inequalityRelations(i)+session.board.sightlineRelations(i)+session.board.dotRelations(i)+session.board.cageRelations(i)+session.board.markRelations(i));
        }
        for(int i=0;i<numbers.length;i++){
            boolean used=family==NumericPracticeFamily.KNIGHT&&java.util.Arrays.asList(entries).contains(symbols[i]);
            numbers[i].setText(family.usesMarkGrid()?markAction(symbols[i]):Integer.toString(symbols[i])+(used?"\nUsed":""));numbers[i].setContentDescription(family.usesMarkGrid()?markAction(symbols[i]):"Enter "+symbols[i]+(used?", already placed":""));
            numbers[i].setEnabled(enabled&&visible.canEdit(selected));
        }
        chooseSquare.setEnabled(enabled&&!session.board.solved);
        clear.setEnabled(enabled&&visible.canEdit(selected));undo.setEnabled(!busy&&visible.canUndo());
        restart.setEnabled(!busy&&visible.canRestart());
    }
}
