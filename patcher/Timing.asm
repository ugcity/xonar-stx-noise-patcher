; ASUS STX x64, pinned build only. Byte writer pushes rdi, reserves
; 20h, then calls us. Its caller's return PC is at entry RSP+30h.
EXTERN OrigWait:PROC, DelayImp:QWORD, Ret44:BYTE, Ret48:BYTE, Ret96:BYTE
.code
GapWait PROC FRAME
    ; Save entry IF in the allocated stack slot. No flags are restored.
    pushfq
    .allocstack 8
    sub rsp,20h
    .allocstack 20h
    .endprolog
    cmp bpl,9Ch
    jne stock
    cmp bl,16h
    jne stock
    mov r10,[rsp+58h]
    lea rax,Ret44
    cmp r10,rax
    je checklevel
    lea rax,Ret48
    cmp r10,rax
    je checklevel
    lea rax,Ret96
    cmp r10,rax
    jne stock
checklevel:
    ; IF clear selects the original timing. Reuse the slot only after this test.
    test dword ptr [rsp+20h],200h
    jz stock
    mov rax,cr8
    cmp eax,1                 ; PASSIVE and APC only
    ja stock
    mov qword ptr [rsp+20h],-10000
    lea r8,[rsp+20h]
    xor ecx,ecx
    xor edx,edx
    call DelayImp
    test eax,eax
    jz done
    mov rcx,rsi
    mov edx,1
stock:
    call OrigWait
done:
    add rsp,28h
    ret
GapWait ENDP
END
