; UNi 1825 x64, pinned build only. Byte writer pushes r14, reserves
; 20h, then calls us. Its caller's return PC is at entry RSP+30h.
EXTERN IntervalImp:QWORD, StallImp:QWORD, DelayImp:QWORD, Ret44:BYTE, Ret48:BYTE, Ret96:BYTE
.code
GapWait PROC FRAME
    ; Save entry IF in the allocated stack slot. No flags are restored.
    pushfq
    .allocstack 8
    sub rsp,20h
    .allocstack 20h
    .endprolog
    cmp sil,9Ch
    jne stock
    cmp r14b,16h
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
stock:
    ; Reproduce the original inline loop, using the local interval slot
    ; for the timestamp. No persistent state or changes to nonvolatile regs.
    xor ecx,ecx
    call IntervalImp
    mov [rsp+20h],rax
again:
    mov ecx,1
    call StallImp
    mov rcx,[rsp+20h]
    call IntervalImp
    cmp rax,10
    jb again
done:
    add rsp,28h
    ret
GapWait ENDP
END
