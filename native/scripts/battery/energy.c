// What a process takes, read from the kernel (proc_pid_rusage), for scripts/battery.sh. Changes nothing.
//   energy SECONDS PID…     one line for each: name  % of a core  million instructions/s  wake-ups/s  mW  MB  % of a core in the programs it started
// Called by the name of a program (perl), it runs that one of the system and writes down what it handed over: COUNTS=FILE gets "NAME ARGUMENTS BYTES"
#include <fcntl.h>
#include <libproc.h>
#include <mach/mach_time.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>
static int stand_in(const char *name, int c, char **v) {
  char path[256], line[256], *buf = malloc(1 << 16), *to = getenv("COUNTS");
  int p[2], st = 0; long all = 0; ssize_t n;
  snprintf(path, sizeof path, "/usr/bin/%s", name);
  if (pipe(p)) return 127;
  pid_t kid = fork();
  if (!kid) { dup2(p[1], 1); close(p[0]); close(p[1]); execv(path, v); _exit(127); }
  close(p[1]);
  while ((n = read(p[0], buf, 1 << 16)) > 0) for (ssize_t at = 0; at < n;) { ssize_t w = write(1, buf + at, n - at); if (w < 0) { at = n; break; } at += w; all += w; }
  waitpid(kid, &st, 0);
  int f = to ? open(to, O_WRONLY | O_APPEND | O_CREAT, 0600) : -1;
  if (f >= 0) { int k = snprintf(line, sizeof line, "%s %d %ld\n", name, c - 1, all); if (write(f, line, k) < 0) { } close(f); }
  return WIFEXITED(st) ? WEXITSTATUS(st) : 1;
}
int main(int c, char **v) {
  const char *me = strrchr(v[0], '/'); me = me ? me + 1 : v[0];
  if (strcmp(me, "energy")) return stand_in(me, c, v);
  if (c < 3) { fprintf(stderr, "energy SECONDS PID…\n"); return 2; }
  int s = atoi(v[1]), n = c - 2 > 32 ? 32 : c - 2, bad = 0; static struct rusage_info_v6 a[32], b[32]; mach_timebase_info_data_t t; mach_timebase_info(&t);
  for (int i = 0; i < n; i++) if (proc_pid_rusage(atoi(v[i + 2]), RUSAGE_INFO_V6, (rusage_info_t *)&a[i])) { fprintf(stderr, "cannot read %s\n", v[i + 2]); return 1; }
  double tick = (double)t.numer / t.denom / 1e9; uint64_t t0 = mach_absolute_time(); sleep(s); double d = (mach_absolute_time() - t0) * tick;
  for (int i = 0; i < n; i++) {
    int p = atoi(v[i + 2]); char name[256] = "?"; proc_name(p, name, sizeof name);
    if (proc_pid_rusage(p, RUSAGE_INFO_V6, (rusage_info_t *)&b[i])) { printf("gone 0 0 0 0 0 0\n"); bad = 1; continue; }
#define D(x) (double)(b[i].x - a[i].x)
    printf("%s %.2f %.1f %.1f %.0f %.0f %.2f\n", name, (D(ri_user_time) + D(ri_system_time)) * tick / d * 100, D(ri_instructions) / d / 1e6, (D(ri_pkg_idle_wkups) + D(ri_interrupt_wkups)) / d,
      D(ri_energy_nj) / d / 1e6, b[i].ri_phys_footprint / 1048576.0, (D(ri_child_user_time) + D(ri_child_system_time)) * tick / d * 100);
  }
  return bad;
}
