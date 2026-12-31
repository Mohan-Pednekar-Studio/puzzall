package com.mohanpednekar.puzzall;

import android.util.AtomicFile;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileNotFoundException;
import java.io.FileOutputStream;
import java.io.IOException;
import java.util.Arrays;

/** Real Android private no-backup AtomicFile adapter. No files/dirs are created
 * at construction. Access only through the serialized MagicPracticeStore. */
final class MagicPracticeAtomicFile implements MagicPracticeStore.Backend {
    private final File directory;
    private final AtomicFile file;
    static MagicPracticeStore openPrivate(File noBackupDirectory, MagicPracticeWire wire) {
        return new MagicPracticeStore(wire,new MagicPracticeAtomicFile(noBackupDirectory));
    }
    private MagicPracticeAtomicFile(File noBackupDirectory) {
        String name=MagicPracticeRecord.FILE_NAME;
        directory=noBackupDirectory;
        file=directory==null?null:new AtomicFile(new File(directory,name));
    }
    private void requireDirectory(boolean write) throws IOException {
        if(file==null||!directory.isDirectory()||!directory.canRead()||(write&&!directory.canWrite()))
            throw new IOException("Private local Magic Square practice directory unavailable");
    }
    private boolean exists(String suffix) { return new File(file.getBaseFile().getPath()+suffix).exists(); }
    private boolean unfinished() { return exists(".bak")||exists(".new"); }

    @Override public byte[] read() throws IOException {
        requireDirectory(false);
        try(FileInputStream stream=file.openRead()) {
            // API26 uses .bak, modern Android uses .new; never adopt if
            // platform recovery could not reconcile either sidecar.
            if(unfinished()) throw new IOException("Local Magic Square practice recovery incomplete");
            byte[] data=new byte[MagicPracticeRecord.MAX_BYTES+1]; int count=0;
            while(count<data.length) {
                int n=stream.read(data,count,data.length-count);
                if(n<0) break;
                if(n==0) throw new IOException("Unexpected zero-length practice read");
                count+=n;
            }
            if(count>MagicPracticeRecord.MAX_BYTES) throw new IOException("Local Magic Square practice record exceeds bound");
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
        if(data==null||data.length==0||data.length>MagicPracticeRecord.MAX_BYTES)
            throw new IOException("Invalid local Magic Square practice write");
        // Prevent accidental use of AtomicFile against an unresolved
        // sidecar. The caller observed a reconciled base while holding lock.
        if(unfinished()) throw new IOException("Local Magic Square practice recovery incomplete");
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
