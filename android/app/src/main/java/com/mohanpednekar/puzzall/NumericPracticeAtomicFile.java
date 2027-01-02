package com.mohanpednekar.puzzall;

import android.util.AtomicFile;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.Arrays;

/** Real Android private no-backup AtomicFile adapter. No files/dirs are created
 * at construction. Access only through the serialized NumericPracticeStore. */
final class NumericPracticeAtomicFile implements NumericPracticeStore.Backend {
    private final File directory;
    private final int maxBytes;
    private final AtomicFile file;
    static NumericPracticeStore openPrivate(File noBackupDirectory, NumericPracticeWire wire) {
        return new NumericPracticeStore(wire,new NumericPracticeAtomicFile(noBackupDirectory,wire.family));
    }
    private NumericPracticeAtomicFile(File noBackupDirectory,NumericPracticeFamily family) {
        this(noBackupDirectory,family.fileName,family.maxBytes);
    }
    static NumericPracticeStore.Backend openMoveRecord(File noBackupDirectory,MovePracticeWire.Family family) {
        return new NumericPracticeAtomicFile(noBackupDirectory,"move-"+family.wire+"-v1.json",MovePracticeStore.MAX_BYTES);
    }
    static NumericPracticeStore.Backend openSpatialRecord(File noBackupDirectory,SpatialPracticeWire.Family family) {
        return new NumericPracticeAtomicFile(noBackupDirectory,"spatial-"+family.id+"-v1.json",SpatialPracticeStore.MAX_BYTES);
    }
    private NumericPracticeAtomicFile(File noBackupDirectory,String name,int boundedBytes) {
        if(!name.matches("[A-Za-z0-9_.-]+")||boundedBytes<=0||boundedBytes>65536)
            throw new IllegalArgumentException("Invalid private record");
        maxBytes=boundedBytes;
        directory=noBackupDirectory;
        file=directory==null?null:new AtomicFile(new File(directory,name));
    }
    private void requireDirectory(boolean write) throws IOException {
        if(file==null||!directory.isDirectory()||!directory.canRead()||(write&&!directory.canWrite()))
            throw new IOException("Private local numeric practice directory unavailable");
    }
    private boolean exists(String suffix) { return new File(file.getBaseFile().getPath()+suffix).exists(); }
    private boolean unfinished() { return exists(".bak")||exists(".new"); }

    @Override public byte[] read() throws IOException {
        requireDirectory(false);
        try(FileInputStream stream=file.openRead()) {
            // API26 uses .bak, modern Android uses .new; never adopt if
            // platform recovery could not reconcile either sidecar.
            if(unfinished()) throw new IOException("Local numeric practice recovery incomplete");
            byte[] data=new byte[maxBytes+1]; int count=0;
            while(count<data.length) {
                int n=stream.read(data,count,data.length-count);
                if(n<0) break;
                if(n==0) throw new IOException("Unexpected zero-length practice read");
                count+=n;
            }
            if(count>maxBytes) throw new IOException("Local numeric practice record exceeds bound");
            return Arrays.copyOf(data,count);
        } catch(FileNotFoundException missing) {
            requireDirectory(false);
            // Sidecar-only interrupted first writes are NOT confirmed missing.
            if(file.getBaseFile().exists()||unfinished())
                throw new IOException("Practice or recovery sidecar unavailable",missing);
            return null;
        }
    }
    @Override public void write(byte[] data) throws IOException {
        requireDirectory(true);
        if(data==null||data.length==0||data.length>maxBytes)
            throw new IOException("Invalid local numeric practice write");
        // Prevent accidental use of AtomicFile against an unresolved
        // sidecar. The caller observed a reconciled base while holding lock.
        if(unfinished()) throw new IOException("Local numeric practice recovery incomplete");
        FileOutputStream stream=file.startWrite();
        try {
            stream.write(data); stream.flush(); stream.getFD().sync();
        } catch(IOException|RuntimeException failure) {
            file.failWrite(stream);
            throw failure;
        }
        file.finishWrite(stream);
        // AtomicFile.finishWrite is void. Store reopens and byte-compares the
        // exact final record before returning the authoritative session.
    }
}
