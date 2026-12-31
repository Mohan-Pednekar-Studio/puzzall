package com.mohanpednekar.puzzall;

import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Objects;

/** Worker-only state boundary: the UI sees only durable, re-evaluated snapshots. */
final class NumericPracticeController {
    enum Status { NEEDS_RELOAD,MISSING,MALFORMED,PLAYABLE }
    private static final int UNDO_LIMIT=128;
    private static final class Edit {
        final int index;final Integer before,after;
        Edit(int index,Integer before,Integer after){this.index=index;this.before=before;this.after=after;}
    }
    static final class ViewState {
        final Status status;final NumericPracticeSession session;private final boolean undoAvailable;
        private ViewState(Status status,NumericPracticeSession session,boolean undoAvailable){
            this.status=status;this.session=session;this.undoAvailable=undoAvailable;
        }
        boolean canStart(){return status!=Status.NEEDS_RELOAD;}
        boolean needsReplacementConfirmation(){return status==Status.PLAYABLE||status==Status.MALFORMED;}
        boolean canEdit(int index){return status==Status.PLAYABLE&&!session.board.solved&&
            index>=0&&index<session.entries().length&&session.board.givens()[index]==null;}
        boolean canUndo(){return status==Status.PLAYABLE&&!session.board.solved&&undoAvailable;}
        boolean canRestart(){return status==Status.PLAYABLE&&!java.util.Arrays.equals(session.entries(),session.board.givens());}
        int filled(){int n=0;if(session!=null)for(Integer value:session.entries())if(value!=null)n++;return n;}
    }
    private final NumericPracticeWire wire;
    private final NumericPracticeStore store;
    private final Deque<Edit> edits=new ArrayDeque<>();
    private NumericPracticeStore.Observation committed;
    NumericPracticeController(NumericPracticeWire wire,NumericPracticeStore store){
        if(wire==null||store==null)throw new IllegalArgumentException("Missing practice boundary");
        this.wire=wire;this.store=store;
    }
    ViewState snapshot(){
        if(committed==null)return new ViewState(Status.NEEDS_RELOAD,null,false);
        switch(committed.status){
            case MISSING:return new ViewState(Status.MISSING,null,false);
            case MALFORMED:return new ViewState(Status.MALFORMED,null,false);
            case RESTORED:return new ViewState(Status.PLAYABLE,committed.session,!edits.isEmpty());
            default:throw new IllegalStateException("Unknown practice observation");
        }
    }
    ViewState reload() throws Exception {committed=null;edits.clear();committed=store.load();return snapshot();}
    ViewState startNew(String band,String rootSeed,boolean confirmed) throws Exception {
        ViewState before=snapshot();
        if(!before.canStart())throw new IllegalStateException("Reload saved practice first");
        if(before.needsReplacementConfirmation()&&!confirmed)throw new IllegalArgumentException("Explicit replacement required");
        NumericPracticeSession next=NumericPracticeSession.generate(wire,band,rootSeed);
        NumericPracticeStore.Observation expected=committed;committed=null;edits.clear();
        committed=expected.status==NumericPracticeStore.Status.MALFORMED?store.replaceMalformed(expected,next):store.startNew(expected,next);
        return snapshot();
    }
    ViewState edit(int index,Integer value) throws Exception {
        ViewState before=snapshot();
        if(!before.canEdit(index))throw new IllegalArgumentException("Cell is not editable");
        if(value!=null&&!NumericPracticeWire.contains(before.session.board.symbols(),value))
            throw new IllegalArgumentException("Unknown number");
        Integer previous=before.session.entries()[index];
        if(Objects.equals(previous,value))return before;
        commit(before.session.edit(index,value));edits.addLast(new Edit(index,previous,value));
        if(edits.size()>UNDO_LIMIT)edits.removeFirst();return snapshot();
    }
    ViewState undo() throws Exception {
        ViewState before=snapshot();if(!before.canUndo())throw new IllegalArgumentException("Nothing to undo");
        Edit last=edits.peekLast();
        if(!before.canEdit(last.index)||!Objects.equals(before.session.entries()[last.index],last.after))
            throw new IllegalStateException("Undo differs from committed input");
        commit(before.session.edit(last.index,last.before));edits.removeLast();return snapshot();
    }
    ViewState restart(boolean confirmed) throws Exception {
        ViewState before=snapshot();
        if(!confirmed||!before.canRestart())throw new IllegalArgumentException("Explicit restart required");
        commit(before.session.restart());edits.clear();return snapshot();
    }
    private void commit(NumericPracticeSession next) throws Exception {
        NumericPracticeStore.Observation expected=committed;committed=null;
        try {committed=store.commitProgress(expected,next);}
        catch(Exception|LinkageError uncertain){edits.clear();throw uncertain;}
    }
}
