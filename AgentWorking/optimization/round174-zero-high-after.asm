* = $2000
entry:
 asl
 tay
 bcc done
 inx
done:
 clc
 ora #0
 rts
