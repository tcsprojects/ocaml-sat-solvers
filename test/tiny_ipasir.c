/* A deliberately naive DPLL solver implementing the IPASIR interface.
   Used only by the test suite to exercise the IPASIR bindings without
   depending on an installed solver. Do not use for real problems. */

#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
  int nvars;
  int *lits; int nlits, caplits;          /* all clauses, 0-terminated */
  int *cur; int ncur, capcur;             /* clause under construction */
  int *assumps; int nassumps, capassumps;
  int *last_assumps; int nlast;           /* assumptions of the last solve */
  signed char *val;                       /* index var: 1 true, -1 false, 0 unassigned */
  int sat;
  void *tdata; int (*tfn)(void *);
  int interrupted;
} S;

static void push(int **a, int *n, int *cap, int x) {
  if (*n == *cap) { *cap = *cap ? 2 * *cap : 16; *a = realloc(*a, sizeof(int) * *cap); }
  (*a)[(*n)++] = x;
}

static void grow(S *s, int v) {
  if (v > s->nvars) {
    s->val = realloc(s->val, v + 1);
    memset(s->val + s->nvars + 1, 0, v - s->nvars);
    s->nvars = v;
  }
}

const char *ipasir_signature(void) { return "tinydpll-0.1"; }
void *ipasir_init(void) { S *s = calloc(1, sizeof(S)); s->val = calloc(1, 1); return s; }
void ipasir_release(void *p) {
  S *s = p; free(s->lits); free(s->cur); free(s->assumps); free(s->last_assumps); free(s->val); free(s);
}
void ipasir_add(void *p, int32_t l) {
  S *s = p; grow(s, abs(l));
  if (l) push(&s->cur, &s->ncur, &s->capcur, l);
  else { for (int i = 0; i < s->ncur; i++) push(&s->lits, &s->nlits, &s->caplits, s->cur[i]);
         push(&s->lits, &s->nlits, &s->caplits, 0); s->ncur = 0; }
}
void ipasir_assume(void *p, int32_t l) { S *s = p; grow(s, abs(l)); push(&s->assumps, &s->nassumps, &s->capassumps, l); }

static int litval(S *s, int l) { int v = s->val[abs(l)]; return l > 0 ? v : -v; }

/* returns 1 sat, 0 unsat, -1 interrupted */
static int dpll(S *s) {
  if (s->tfn && s->tfn(s->tdata)) return -1;
  int *trail = malloc(sizeof(int) * (s->nvars + 1)), nt = 0, changed = 1, conflict = 0;
  while (changed && !conflict) {               /* unit propagation */
    changed = 0;
    for (int i = 0; i < s->nlits && !conflict; ) {
      int satisfied = 0, unassigned = 0, unit = 0, j = i;
      for (; s->lits[j]; j++) {
        int lv = litval(s, s->lits[j]);
        if (lv > 0) satisfied = 1; else if (lv == 0) { unassigned++; unit = s->lits[j]; }
      }
      if (!satisfied) {
        if (unassigned == 0) conflict = 1;
        else if (unassigned == 1) { s->val[abs(unit)] = unit > 0 ? 1 : -1; trail[nt++] = abs(unit); changed = 1; }
      }
      i = j + 1;
    }
  }
  int r = 0;
  if (!conflict) {
    int v = 1; while (v <= s->nvars && s->val[v]) v++;
    if (v > s->nvars) r = 1;
    else {
      for (int b = 1; b >= -1 && r == 0; b -= 2) { s->val[v] = b; r = dpll(s); }
      if (r != 1) s->val[v] = 0;
    }
  }
  if (r != 1) for (int i = 0; i < nt; i++) s->val[trail[i]] = 0;
  free(trail);
  return r;
}

int ipasir_solve(void *p) {
  S *s = p;
  memset(s->val, 0, s->nvars + 1);
  free(s->last_assumps); s->last_assumps = s->assumps; s->nlast = s->nassumps;
  s->assumps = NULL; s->nassumps = s->capassumps = 0;
  int r = 1;
  for (int i = 0; i < s->nlast; i++) {
    int l = s->last_assumps[i];
    if (litval(s, l) < 0) { r = 0; break; }
    s->val[abs(l)] = l > 0 ? 1 : -1;
  }
  if (r) r = dpll(s);
  s->sat = r == 1;
  if (!s->sat) memset(s->val, 0, s->nvars + 1);
  return r == 1 ? 10 : r == 0 ? 20 : 0;
}
int32_t ipasir_val(void *p, int32_t l) {
  S *s = p; if (!s->sat || abs(l) > s->nvars) return 0;
  int v = litval(s, l); return v > 0 ? l : v < 0 ? -l : 0;
}
/* over-approximation: every assumption of the last call counts as failed */
int ipasir_failed(void *p, int32_t l) {
  S *s = p; for (int i = 0; i < s->nlast; i++) if (s->last_assumps[i] == l) return 1; return 0;
}
void ipasir_set_terminate(void *p, void *d, int (*f)(void *)) { S *s = p; s->tdata = d; s->tfn = f; }
