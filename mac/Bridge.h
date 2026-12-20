#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
typedef struct Job Job;
typedef struct View View;
typedef struct { uint64_t size,dev,ino; int64_t time,nano; } Info;
Job * _Nonnull wnew(void);
void wdrop(Job * _Nonnull);
bool wbind(Job * _Nonnull,const char * _Nonnull);
void wfail(Job * _Nonnull);
void wstop(Job * _Nonnull);
uint64_t wlive(Job * _Nonnull,int32_t);
int32_t wscan(Job * _Nonnull,const char * _Nonnull,bool);
View * _Nonnull wfind(Job * _Nonnull,const char * _Nonnull,int32_t,int32_t,bool,uint64_t);
void wend(View * _Nonnull);
uint64_t wsum(View * _Nonnull,size_t,bool);
uint64_t wmax(View * _Nonnull);
size_t wid(View * _Nonnull,size_t);
Info winfo(Job * _Nonnull,size_t);
void whide(Job * _Nonnull,size_t,bool);
bool wsame(Job * _Nonnull,size_t);
char * _Nonnull wtext(Job * _Nonnull,size_t,int32_t);
void wfree(char * _Nonnull);
