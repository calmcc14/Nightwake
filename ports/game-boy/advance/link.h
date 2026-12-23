/* GBA multiplayer serial mode, 115200 baud. The cable chooses the clock
   master; Host and Join are independent in-game roles.
   A packet starts with the unique 0xd7 byte; all seven-bit payload fields use
   a checked snapshot. ISR owns byte positions, main owns the match state. */
#define LINK_HOST 1
#define LINK_JOIN 2
#define LP_LOBBY 0
#define LP_READY 1
#define LP_LIVE  2
#define LP_FINAL 3
#define MARKER 0xd7

volatile u8 link_role, link_seq;
static volatile u8 tx_pos, rx_pos, tx_buf[4], rx_buf[4], published[4], received[4];
u8 link_phase, peer_phase, peer_ready, seconds, handicap, respawn, vs_result;
u16 peer_score;
static u16 last_packet, vs_next_second, vs_ready_at, vs_shown_at, vs_respawn_at;
static u8 seen_seq, vs_rng;

static u8 link_next(void){
 u8 b;
 if(tx_pos==0){
  tx_buf[0]=published[0];tx_buf[1]=published[1];tx_buf[2]=published[2];tx_buf[3]=published[3];
  ++tx_pos;return MARKER;
 }
 if(tx_pos<=4){b=tx_buf[tx_pos-1];++tx_pos;return b;}
 tx_pos=0;return (tx_buf[0]^tx_buf[1]^tx_buf[2]^tx_buf[3]^0x49)&0x7f;
}
static void serial_byte(u8 b){
 if(!link_role)return;
 if(b==MARKER)rx_pos=1;
 else if(rx_pos&&b<128){
  if(rx_pos<=4)rx_buf[rx_pos++-1]=b;
  else{
   rx_pos=0;
   if(b==((rx_buf[0]^rx_buf[1]^rx_buf[2]^rx_buf[3]^0x49)&0x7f)
      &&(collection_link?
        (rx_buf[0]==0x38&&rx_buf[2]<=3&&rx_buf[3]==0&&
         !(((rx_buf[1]>>3)&7)&~rx_buf[1])&&
         (!rx_buf[2]||(rx_buf[1]&(1<<(rx_buf[2]-1))))):
        (rx_buf[0]>=0x34&&rx_buf[0]<=0x37&&rx_buf[3]<=60))){
    received[0]=rx_buf[0];received[1]=rx_buf[1];received[2]=rx_buf[2];received[3]=rx_buf[3];++link_seq;
   }
  }
 }else rx_pos=0;

}
#define R_SIOMEM HW16(0x04000120)
#define R_SIOCNT HW16(0x04000128)
#define R_SEND HW16(0x0400012a)
#define R_RCNT HW16(0x04000134)
#define R_IF HW16(0x04000202)
#define MULTI 0x6003
static u16 frame_clock(void){return gba_frame;}
static void queue_byte(void){R_SEND=((0xa0|link_role)<<8)|link_next();}
static void publish(void) {
 if(collection_link){
  published[0]=0x38;published[1]=collect_owned|(collect_equipped<<3)|(collect_badge<<6);
  published[2]=collect_offer;published[3]=0;
 }else{published[0]=0x34|link_phase;published[1]=score&0x7f;published[2]=score>>7;published[3]=seconds;}
}
static void link_reset(u8 role) {
 R_RCNT=0x8000;R_IF=0x80;link_role=role;link_seq=0;seen_seq=0;tx_pos=0;rx_pos=0;peer_ready=0;peer_phase=LP_LOBBY;
 link_phase=LP_LOBBY;published[0]=0x34;published[1]=0;published[2]=0;published[3]=60;
 if(role){R_RCNT=0;R_SIOCNT=MULTI;queue_byte();}
}
static u8 link_snapshot(u16 now) {
 if(seen_seq==link_seq)return 0;
 seen_seq=link_seq;peer_phase=received[0]&3;peer_score=received[1]|((u16)received[2]<<7);
 last_packet=now;peer_ready=1;return 1;
}
static void link_poll(u16 now){
 if(link_snapshot(now))dirty=1;
 if(peer_ready&&(u16)(now-last_packet)>105){peer_ready=0;dirty=1;}
 publish();
 if(R_IF&0x80){
  u16 ctl=R_SIOCNT, remote=0xffff;
  u8 id=(ctl>>4)&3;
  R_IF=0x80;
  if(id<2&&!(ctl&0x40))remote=HW16(0x04000120+2*(id^1));
  if((remote>>8)==(0xa0|(link_role==LINK_HOST?LINK_JOIN:LINK_HOST)))serial_byte((u8)remote);
  else serial_byte(0xff);
  queue_byte();
  return; /* give the external unit a full frame to queue its next word */
 }
 if((R_SIOCNT&0x8c)==8)R_SIOCNT=MULTI|0x80; /* cable parent, ready, idle */
}
