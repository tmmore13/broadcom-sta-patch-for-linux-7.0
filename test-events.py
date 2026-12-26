"""Exercise actual station-event branches with stubbed firmware and cfg80211."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent
PREAMBLE = r'''
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
#include <stdio.h>
typedef uint8_t u8;
typedef uint16_t u16;
typedef uint32_t u32;
enum {WLC_E_LINK, WLC_E_DEAUTH_IND, WLC_E_DISASSOC_IND, WLC_E_SET_SSID,
      WLC_EVENT_MSG_LINK=1, WL_STATUS_CONNECTED=1, WL_STATUS_CONNECTING=2,
      WLC_E_STATUS_SUCCESS=0, WLC_E_STATUS_NO_NETWORKS=3,
      ETHER_ADDR_LEN=6, WLAN_STATUS_SUCCESS=0, WLAN_STATUS_AUTH_TIMEOUT=16};
struct cfg80211_bss { u8 bssid[6]; } ap;
struct profile { bool active; u8 bssid[6]; } profile;
struct state { int status; struct profile *profile; u8 bssid[6]; } state;
typedef struct {u8 ea[6]; int val;} scb_val_t;
static int success, failure, disconnected, resets, available, missing_success;
static int test_and_clear_bit(int mask, int *p) {
    int value=*p & mask; *p &= ~mask; return value;
}
#define test_bit(m,p) (*(p)&(m))
#define set_bit(m,p) (*(p)|=(m))
#define clear_bit(m,p) (*(p)&=~(m))
#define WL_DBG(...)
#define wl_link_up(...)
#define wl_link_down(...)
#define wl_init_prof(...) (resets++)
#define dtoh32(x) (x)
#define htod32(x) (x)
#define wl_get_assoc_ies(w) 0
#define wl_update_bss_info(w) (available ? 0 : -1)
#define wl_join_bss(w) (available ? &ap : NULL)
#define wl_dev_ioctl(...) 0
#define netdev_warn(...)
#define cfg80211_disconnected(...) (disconnected++)
#define cfg80211_connect_timeout(...) (failure++)
#define cfg80211_connect_result(d,a,b,c,f,g,status,h) report(status,available)
#define cfg80211_connect_bss(d,a,b,c,f,g,h,status,i,j) report(status,b!=NULL)
static void report(int status,int valid) {
    if(status) failure++;
    else {success++; if(!valid) missing_success++;}
}
#define WLAN_REASON_DEAUTH_LEAVING 3
#define wl_bss_connect_done(w,d,e,x,c) done(c)
static int done(bool completed) {
    struct state *wl=&state;
    struct {u8 addr[6];} msg={0}, *e=&msg;
    int err=0;
'''
MAIN = r'''
static void reset(int found) {
    state=(struct state){WL_STATUS_CONNECTING,&profile,{0}};
    profile.active=false;
    success=failure=disconnected=resets=missing_success=0;
    available=found;
}
int main(void) {
    reset(0);
    event_in(WLC_E_LINK,1,0);
    printf("success without AP record=%d\n",missing_success);
    assert(missing_success==BASE);
    if(!BASE) assert(failure==1 && !profile.active && !state.status);
    reset(1);
    event_in(WLC_E_LINK,0,0);
    printf("profile clears on stray link-down=%d\n",resets);
    assert(resets==BASE);
    event_in(WLC_E_LINK,1,0);
    event_in(WLC_E_LINK,1,0);
    assert(success==1 && !failure);
    event_in(WLC_E_DEAUTH_IND,0,0);
    event_in(WLC_E_LINK,0,0);
    if(!BASE) assert(disconnected==1 && !state.status);
    reset(1);
    event_in(WLC_E_SET_SSID,0,7);
    event_in(WLC_E_SET_SSID,0,7);
    printf("terminal failures for duplicate failed joins=%d\n",failure);
    assert(failure==!BASE);
    return 0;
}
'''
for label, package in [
    ("Ubuntu", Path.home() / "broadcom-driver-backup/20261226T041905Z/pristine-packages"),
    ("candidate", ROOT / "out"),
]:
    with TemporaryDirectory() as tmp:
        run(["dpkg-deb", "-x", next(package.glob("broadcom-sta-dkms_*.deb")), tmp], check=True)
        text = next(Path(tmp).glob("usr/src/*/src/wl/sys/wl_cfg80211_hybrid.c")).read_text()
        start = text.index("if (test_and_clear_bit(WL_STATUS_CONNECTING", text.index("static s32\nwl_bss_connect_done"))
        end = text.index("\n}", start) + 2
        handler = text.index("if (!wl_is_ibssmode(wl)) {", text.index("static s32\nwl_notify_connect_status"))
        stop = text.index("\n\telse {", handler)
        c = PREAMBLE + text[start:end] + r'''
#define KERNEL_VERSION(x,y,z) ((x)*10000+(y)*100+(z))
#define LINUX_VERSION_CODE 70000
#define wl_is_ibssmode(w) 0
static void event_in(int event,int flags,int status) {
    struct state *wl=&state;
    struct {u32 reason;} msg={3}, *e=&msg;
''' + text[handler:stop] + "\n}\n" + MAIN
        exe = Path(tmp) / "test"
        print(label, flush=True)
        run(["gcc", "-std=c11", "-fsanitize=undefined", "-fno-sanitize-recover=all",
             f"-DBASE={int(label == 'Ubuntu')}", "-x", "c", "-", "-o", exe],
            input=c, text=True, check=True)
        run([exe], check=True)
