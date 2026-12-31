/* AmigaOS entry point for the SQLite shell that WeLite runs.
   shell.c is compiled with -Dmain=wl_shell_main -Dexit=wl_exit. */
#include <setjmp.h>
#include <pwd.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
#include <proto/exec.h>
#include <exec/tasks.h>
#include "sqlite3.h"

#define WL_STACK_SIZE (512 * 1024)

extern int wl_shell_main(int argc, char **argv);
static void wl_close_databases(void);

/* A shell command inherits only a few KiB of stack. A BSS stack needs no
   free and disappears with the program. */
static long wl_stack[WL_STACK_SIZE / sizeof(long)];
static struct StackSwapStruct wl_swap;
static jmp_buf wl_env;
static int wl_argc, wl_code;
static char **wl_argv;

void wl_exit(int code)
{
  wl_code = code;
  longjmp(wl_env, 1);
}

static void __attribute__((noinline)) wl_run(void)
{
  if (!setjmp(wl_env))
    wl_code = wl_shell_main(wl_argc, wl_argv);
}

int main(int argc, char **argv)
{
  wl_argc = argc;
  wl_argv = argv;
  wl_swap.stk_Lower = wl_stack;
  wl_swap.stk_Upper = (ULONG)(wl_stack + WL_STACK_SIZE / sizeof(long));
  wl_swap.stk_Pointer = (APTR)(wl_stack + WL_STACK_SIZE / sizeof(long));
  StackSwap(&wl_swap);
  wl_run();
  wl_close_databases();
  StackSwap(&wl_swap);
  return wl_code;
}

/* A dot-file lock is a directory on disk, so unlike a POSIX lock it stays when
   the shell exits on an error without closing the database. shell.c is compiled
   to open and close through these, so anything left open is closed (rolling
   back and unlocking) before the program exits. */
#define WL_DATABASES 16
static sqlite3 *wl_databases[WL_DATABASES];

static void wl_track(sqlite3 *db)
{
  int i;
  for (i = 0; db && i < WL_DATABASES; i++)
    if (!wl_databases[i])
    {
      wl_databases[i] = db;
      break;
    }
}

static void wl_forget(sqlite3 *db)
{
  int i;
  for (i = 0; i < WL_DATABASES; i++)
    if (wl_databases[i] == db)
      wl_databases[i] = 0;
}

int wl_open(const char *name, sqlite3 **db)
{
  int rc = sqlite3_open(name, db);
  wl_track(*db);
  return rc;
}

int wl_open_v2(const char *name, sqlite3 **db, int flags, const char *vfs)
{
  int rc = sqlite3_open_v2(name, db, flags, vfs);
  wl_track(*db);
  return rc;
}

int wl_close(sqlite3 *db)
{
  int rc = sqlite3_close(db);
  if (rc == SQLITE_OK)
    wl_forget(db);
  return rc;
}

static void wl_close_databases(void)
{
  int i;
  sqlite3_stmt *statement;
  for (i = 0; i < WL_DATABASES; i++)
    if (wl_databases[i])
    {
      while ((statement = sqlite3_next_stmt(wl_databases[i], 0)) != 0)
        sqlite3_finalize(statement);
      sqlite3_close_v2(wl_databases[i]);
      wl_databases[i] = 0;
    }
}

/* AmigaDOS file systems have no POSIX byte-range locks, and a Unix-style
   absolute path would turn "Work:data.db" into a path under the current
   directory. Use dot-file locking and keep names as AmigaDOS wrote them. */
static int wl_fullpath(sqlite3_vfs *vfs, const char *name, int size, char *out)
{
  (void)vfs;
  if ((int)strlen(name) >= size)
    return SQLITE_CANTOPEN;
  strcpy(out, name);
  return SQLITE_OK;
}

int wl_sqlite_init(const char *unused)
{
  static sqlite3_vfs vfs;
  sqlite3_vfs *base = sqlite3_vfs_find("unix-dotfile");
  (void)unused;
  if (!base)
    return SQLITE_ERROR;
  vfs = *base;
  vfs.zName = "amiga";
  vfs.pNext = 0;
  vfs.xFullPathname = wl_fullpath;
  return sqlite3_vfs_register(&vfs, 1);
}

/* libnix extends a file when seeking past its end, so reading the header of a
   new database would leave a short file that is no longer a database. */
ssize_t wl_pread(int fd, void *buffer, size_t count, off_t offset)
{
  off_t size = lseek(fd, 0, SEEK_END);
  if (size < 0)
    return -1;
  if (offset >= size)
    return 0;
  if (lseek(fd, offset, SEEK_SET) != offset)
    return -1;
  return read(fd, buffer, count);
}

ssize_t wl_pwrite(int fd, const void *buffer, size_t count, off_t offset)
{
  static const char zero[512];
  off_t size = lseek(fd, 0, SEEK_END);
  if (size < 0)
    return -1;
  while (size < offset)
  {
    size_t part = offset - size < (off_t)sizeof(zero) ? (size_t)(offset - size) : sizeof(zero);
    ssize_t done = write(fd, zero, part);
    if (done <= 0)
      return -1;
    size += done;
  }
  if (lseek(fd, offset, SEEK_SET) != offset)
    return -1;
  return write(fd, buffer, count);
}

struct passwd *getpwuid(uid_t uid)
{
  (void)uid;
  return 0;
}

/* AmigaDOS has no Unix owners or modes to copy onto journal files. */
int fchmod(int fd, mode_t mode)
{
  (void)fd;
  (void)mode;
  return 0;
}

int fchown(int fd, uid_t owner, gid_t group)
{
  (void)fd;
  (void)owner;
  (void)group;
  return 0;
}
