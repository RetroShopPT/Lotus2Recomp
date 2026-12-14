/* Thin C ABI for the headless process qualification host. The state machine
 * is the pinned AmigaRecompKit implementation, not a second supervisor. */
#include "ark_session.h"
#include <stdlib.h>

typedef struct {
    ArkSession session;
    ArkGameAdapter adapter;
} WorkerBinding;
typedef int (*Preflight)(const void *);
typedef void *(*Create)(const void *);
typedef void (*Destroy)(void *);
typedef int (*Reset)(void *);

WorkerBinding *mg_session_new(Preflight preflight,Create create,Destroy destroy,Reset reset){
    if(!preflight||!create||!destroy||!reset)return NULL;
    WorkerBinding *b=calloc(1,sizeof *b);
    if(!b)return NULL;
    b->adapter=(ArkGameAdapter){"lotus2-worker",preflight,create,destroy};
    if(!ark_session_init(&b->session,NULL,reset)){free(b);return NULL;}
    return b;
}
int mg_session_launch(WorkerBinding *b,const void *resources,ArkSessionTicket *t){
    return b&&ark_session_begin_launch(&b->session,&b->adapter,resources,t);
}
int mg_session_stop(WorkerBinding *b,ArkSessionTicket *t){
    return b&&ark_session_begin_stop(&b->session,t);
}
int mg_session_ack(WorkerBinding *b,const ArkSessionTicket *t,unsigned barrier){
    return b&&t&&ark_session_ack(&b->session,*t,barrier);
}
int mg_session_fail(WorkerBinding *b,const ArkSessionTicket *t){
    return b&&t&&ark_session_fail(&b->session,*t);
}
int mg_session_finish(WorkerBinding *b,const ArkSessionTicket *t){
    return b&&t?(int)ark_session_finish(&b->session,*t):ARK_SESSION_INVALID;
}
int mg_session_accepts(WorkerBinding *b,const ArkSessionTicket *t){
    return b&&t&&ark_session_accepts(&b->session,*t);
}
int mg_session_phase(const WorkerBinding *b){
    return b?(int)b->session.phase:-1;
}
int mg_session_free(WorkerBinding *b){
    if(!b||b->session.phase!=ARK_SESSION_IDLE||b->session.game||
       b->session.pending||b->session.busy)return 0;
    free(b);return 1;
}
