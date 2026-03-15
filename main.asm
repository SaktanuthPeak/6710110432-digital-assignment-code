; Project: Smart Parking System
.include "m328pdef.inc"  ; ดึงไลบรารีของชิป ATmega328P

.def temp = r16          ; ตั้งชื่อ r16 ว่า temp
.def slots = r18         ; ตั้งชื่อ r18 ว่า slots สําหรับเก็บจํานวนช่องว่าง

; Interrupt Vector Table
.org 0x0000              ; ตำแหน่งเริ่มต้นของโปรแกรม
    rjmp RESET           ; กระโดดไปที่ label RESET
.org INT0addr            ; ตำแหน่งทางออก
    rjmp ISR_INT0        ; กระโดดไปโปรแกรมย่อยสําหรับทางออก
.org PCI1addr            ; ตำแหน่งขัดจังหวะ PCINT1
    rjmp ISR_PCINT1      ; กระโดดไปโปรแกรมย่อย ISR_PCINT1

; Initialization
RESET:
    ldi temp, high(RAMEND) ; โหลดตำแหน่งไบต์บนสุดของ RAM 
    out SPH, temp          ; ตั้งค่า Stack Pointer (High)
    ldi temp, low(RAMEND)  ; โหลดตำแหน่งบนสุดของ RAM (ไบต์ต่ำ)
    out SPL, temp          ; ตั้งค่า Stack Pointer (Low)

    ldi temp, 0x00         ; เตรียมค่า 0
    out DDRC, temp         ; กำหนดพอร์ต C เป็น Input ทั้งหมด
    ldi temp, 0xFF         ; เตรียมค่า 1 ทุกบิต
    out PORTC, temp        ; เปิดวงจร Pull-up ให้พอร์ต C ทั้งหมด

    ldi temp, 0xFB         ; เตรียมค่า 1111 1011
    out DDRD, temp         ; กำหนดพอร์ต D เป็น Output
    ldi temp, 0x04         ; เตรียมค่า 0000 0100
    out PORTD, temp        ; เปิด Pull-up ให้เฉพาะขา PD2 (INT0)

    ldi temp, 0x3E         ; เตรียมค่า 0011 1110
    out DDRB, temp         ; กำหนด PB1-PB5 เป็น Output
    ldi temp, 0x00         ; เตรียมค่า 0
    out PORTB, temp        ; ปิดเอาต์พุตพอร์ต B เริ่มต้น

    ldi temp, high(39999)  ; ตั้งค่าคาบเวลา PWM 
    sts ICR1H, temp        ; เก็บลงรีจิสเตอร์ ICR1H (สร้างคลื่น 50Hz)
    ldi temp, low(39999)   ; ตั้งค่าคาบเวลา PWM (ไบต์ต่ำ)
    sts ICR1L, temp        ; เก็บลงรีจิสเตอร์ ICR1L
    ldi temp, high(1999)   ; ตั้ง Duty Cycle 1ms (มอเตอร์มุม 0 องศา) ไบต์สูง
    sts OCR1AH, temp       ; เก็บลงรีจิสเตอร์ OCR1AH
    ldi temp, low(1999)    ; ตั้ง Duty Cycle 1ms (มอเตอร์มุม 0 องศา) ไบต์ต่ำ
    sts OCR1AL, temp       ; เก็บลงรีจิสเตอร์ OCR1AL
    ldi temp, (1<<COM1A1)|(1<<WGM11)          ; เลือกโหมด Fast PWM
    sts TCCR1A, temp                          ; บันทึกโหมดลง TCCR1A
    ldi temp, (1<<WGM13)|(1<<WGM12)|(1<<CS11) ; ตั้งค่า Prescaler = 8
    sts TCCR1B, temp                          ; บันทึกลง TCCR1B

    ldi temp, (1<<ISC01)   ; ให้ INT0 ทำงานขาลง
    sts EICRA, temp        ; บันทึกเงื่อนไขลง EICRA
    ldi temp, (1<<INT0)    ; เปิดใช้งาน INT0
    out EIMSK, temp        ; บันทึกคำสั่งเปิดลง EIMSK

    ldi temp, (1<<PCIE1)   ; เปิดใช้งานกลุ่ม PCINT1
    sts PCICR, temp        ; บันทึกลง PCICR
    ldi temp, 0x1F         ; 0001 1111 เลือกเฉพาะ PC0-PC4
    sts PCMSK1, temp       ; กรองเอาแค่เซนเซอร์ 5 ตัว

    rcall UPDATE_STATUS    ; เรียกอัปเดตหน้าจอ 1 ครั้งตอนเปิดเครื่อง

    sei                    ; เปิดสวิตช์หลักให้ระบบ Interrupt ทำงาน

; Main Loop
MAIN_LOOP:
    rjmp MAIN_LOOP         ; วนอยู่กับที่ CPU ไม่ทำอะไร (รอ Interrupt อย่างเดียว)

; Interrupt Service Routines

; Interrupt ที่ขาออก
ISR_INT0:
    push temp              ; เซฟค่า temp ลง Stack
    in temp, SREG          ; เก็บ SREG ไว้ใน temp ก่อน
    push temp              ; เซฟ SREG ลง Stack

    rcall OPEN_GATE        ; เรียกเปิดไม้กั้น 3 วินาที

    ldi temp, (1<<INTF0)   ; เตรียมบิตเคลียร์ flag INT0
    out EIFR, temp         ; ล้างคิวขยะของเซ็นเซอร์ทางออก
    ldi temp, (1<<PCIF1)   ; เตรียมบิตเคลียร์ flag PCINT1
    out PCIFR, temp        ; ล้างคิวขยะของเซ็นเซอร์ทางเข้า/ช่องจอด

    pop temp               ; ดึงค่า SREG กลับจาก Stack
    out SREG, temp         ; คืนค่าให้สถานะระบบ
    pop temp               ; ดึงค่า temp กลับจาก Stack
    reti                   ; จบการทำงาน Interrupt

; Interrupt สําหรับขาเข้าและช่องจอด
ISR_PCINT1:
    push temp              ; เซฟค่า temp ลง Stack
    in temp, SREG          ; ดึงค่าสถานะ SREG
    push temp              ; เซฟ SREG ลง Stack

    rcall UPDATE_STATUS    ; สั่งนับที่ว่างและอัปเดตจอ 7-Segment ทันที

    sbic PINC, 4           ; ตรวจสอบว่ามีรถอยู่หน้าทางเข้าไหม
    rjmp END_PCINT         ; ถ้าไม่มี กระโดดข้ามไปจบการทำงาน

    cpi slots, 0           ; ตรวจสอบว่าที่ว่างเต็มหรือไม่
    breq PCINT_FULL        ; ถ้าเต็มให้กระโดดไปป้าย PCINT_FULL

    rcall OPEN_GATE        ; ถ้ารถเข้าได้ เรียกเปิดไม้กั้น

    ldi temp, (1<<INTF0)   ; เตรียมบิตเคลียร์ flag INT0
    out EIFR, temp         ; ล้างคิวขยะของเซ็นเซอร์ทางออก
    ldi temp, (1<<PCIF1)   ; เตรียมบิตเคลียร์ flag PCINT1
    out PCIFR, temp        ; ล้างคิวของเซ็นเซอร์ทางเข้า/ช่องจอด
    rjmp END_PCINT         ; กระโดดข้ามเสียงเตือนไปจบโปรแกรม

PCINT_FULL:
    rcall BUZZER_BEEP      ; เมื่อที่จอดเต็มให้เรียกเสียงเตือนห้ามเข้า

END_PCINT:
    pop temp               ; ดึงค่า SREG กลับ
    out SREG, temp         ; คืนค่า SREG
    pop temp               ; ดึงค่า temp กลับ
    reti                   ; จบการทำงาน Interrupt

; Subroutines

UPDATE_STATUS:
    ldi slots, 0           ; รีเซ็ตค่าตัวนับช่องว่างเป็น 0
    in temp, PINC          ; อ่านข้อมูลจากเซ็นเซอร์พอร์ต C
    sbrc temp, 0           ; ถ้าช่อง 1 ว่าง (บิต 0 เป็น 1) ให้ข้ามบรรทัดถัดไป
    inc slots              ; เพิ่มค่าช่องว่าง +1
    sbrc temp, 1           ; ถ้าช่อง 2 ว่าง ให้ข้าม
    inc slots              ; เพิ่มค่าช่องว่าง +1
    sbrc temp, 2           ; ถ้าช่อง 3 ว่าง ให้ข้าม
    inc slots              ; เพิ่มค่าช่องว่าง +1
    sbrc temp, 3           ; ถ้าช่อง 4 ว่าง ให้ข้าม
    inc slots              ; เพิ่มค่าช่องว่าง +1
    
    push ZH                ; เซฟ Z-Pointer (High)
    push ZL                ; เซฟ Z-Pointer (Low)
    ldi ZH, high(SEG_TABLE * 2) ; ชี้ไปตำแหน่งตาราง 7-Segment (ไบต์สูง)
    ldi ZL, low(SEG_TABLE * 2)  ; ชี้ไปตำแหน่งตาราง 7-Segment (ไบต์ต่ำ)
    add ZL, slots          ; นำจำนวนช่องว่างบวกเพื่อเลื่อนตำแหน่ง
    clr temp               ; เตรียมค่า 0
    adc ZH, temp           ; นำตัวทดไปบวกกับไบต์สูง
    lpm temp, Z            ; โหลดข้อมูลจาก Flash Memory ใส่ temp
    ori temp, 0x04         ; บังคับบิตที่ 2 ให้เป็น 1 (กันไปปิดขา INT0)
    out PORTD, temp        ; โชว์ตัวเลขออกหน้าจอ
    pop ZL                 ; คืนค่า Z-Pointer (Low)
    pop ZH                 ; คืนค่า Z-Pointer (High)
    
    cpi slots, 0           ; ที่จอดรถเต็มไหม
    breq STATUS_FULL       ; ถ้าเต็มให้กระโดดไปเปิดไฟแดง
    sbi PORTB, 2           ; เปิดไฟเขียว
    cbi PORTB, 3           ; ปิดไฟแดง
    ret                    ; จบฟังก์ชัน
STATUS_FULL:
    cbi PORTB, 2           ; ปิดไฟเขียว
    sbi PORTB, 3           ; เปิดไฟแดง
    ret                    ; จบฟังก์ชัน

OPEN_GATE:
    sbi PORTB, 5           ; เปิดเสียงเตือน Buzzer 1 ครั้ง
    rcall DELAY_100MS      ; หน่วงเวลา 100ms
    cbi PORTB, 5           ; ปิดเสียงเตือน
    
    ldi temp, high(3999)   ; โหลดค่า 2ms (มุม 90 องศา) ไบต์สูง
    sts OCR1AH, temp       ; สั่งมอเตอร์ยกไม้กั้น
    ldi temp, low(3999)    ; โหลดค่า 2ms ไบต์ต่ำ
    sts OCR1AL, temp       ; สั่งมอเตอร์ยกไม้กั้น
    
    ldi r17, 15            ; ตั้งลูปกะพริบไฟ 15 รอบ (3 วินาที)
BLINK_LOOP:
    sbi PORTB, 4           ; เปิดไฟเหลือง
    rcall DELAY_100MS      ; หน่วงเวลา 100ms
    cbi PORTB, 4           ; ปิดไฟเหลือง
    rcall DELAY_100MS      ; หน่วงเวลา 100ms
    dec r17                ; ลดค่ารอบลง 1
    brne BLINK_LOOP        ; ถ้ายังไม่เหลือ 0 ให้วนซ้ำ
    
    ldi temp, high(1999)   ; โหลดค่า 1ms (มุม 0 องศา) ไบต์สูง
    sts OCR1AH, temp       ; สั่งมอเตอร์เอาไม้กั้นลง
    ldi temp, low(1999)    ; โหลดค่า 1ms ไบต์ต่ำ
    sts OCR1AL, temp       ; สั่งมอเตอร์เอาไม้กั้นลง
    rcall DELAY_100MS      ; หน่วงเวลารอมอเตอร์ทำงาน
    rcall DELAY_100MS      ; หน่วงเวลาเพิ่มให้มอเตอร์ลงสุด
    ret                    ; จบฟังก์ชัน

BUZZER_BEEP:
    sbi PORTB, 5           ; เปิดเสียงเตือน
    rcall DELAY_100MS      ; หน่วงเวลา 100ms
    cbi PORTB, 5           ; ปิดเสียงเตือน
    rcall DELAY_100MS      ; หน่วงเวลา 100ms
    ret                    ; จบฟังก์ชัน

DELAY_100MS:
    ldi r20, 10            ; ตั้งรอบลูปชั้นนอกสุด 10 รอบ
L1: ldi r21, 200           ; ตั้งรอบลูปชั้นกลาง 200 รอบ
L2: ldi r22, 250           ; ตั้งรอบลูปชั้นในสุด 250 รอบ
L3: nop                    ; ไม่ทำอะไร 1 Clock Cycle
    dec r22                ; ลดค่าลูปใน
    brne L3                ; วนลูปในจนกว่าจะเป็น 0
    dec r21                ; ลดค่าลูปกลาง
    brne L2                ; วนลูปกลางจนกว่าจะเป็น 0
    dec r20                ; ลดค่าลูปนอก
    brne L1                ; วนลูปนอกจนกว่าจะเป็น 0
    ret                    ; จบฟังก์ชันหน่วงเวลา

; 5. Lookup Table
SEG_TABLE:
    .db 0x7B, 0x0A, 0xB3, 0x9B, 0xCA, 0x00  ; ชุดข้อมูลจอ 7-Segment สำหรับเลข 0-4