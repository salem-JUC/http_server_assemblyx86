.intel_syntax noprefix

.global _start

.section .rodata # read-only data
        response:
                .asciz "HTTP/1.0 200 OK\r\n\r\n"
.section .data



        # struct sockaddr_in (AF_INET = 2 , port = 80 , ip = 0.0.0.0 , 0)
        sockaddr_in:
                .word 0x2                  # AF_INET
                .word 0x5000             # Port 80 (Big Endian)
                .long 0x0                       # 127.0.0.1 (Big Endian)
                .quad 0x0                  # 8 bytes paddingmy_addr\

        request_buffer:
                .skip 0x2000
        target_file:
                .skip 0x1000
        file_content:
                .skip 0xffff

.section .text
_start:

        # r12 = socket file desc
        # r13 = connection file desc
        # r14 = target file file desc

        # socket syscall socket(type = AF_INET = 2 , mode = SOCK_STREAM = 1 , protocol = 0 default)
        mov rax, 0x29 # socket systemcall code
        mov rdi, 0x2 # type AF_INET param
        mov rsi, 0x1 #
        mov rdx, 0x0 # protocol 0 default
        syscall # rax = fd for socket
        mov r12, rax


        # bind syscall bind( socker fd in rdi , sockaddr_in in rsi , size = 16 byte)
        mov rdi, r12 # move socket fd to rdi arg0
        mov rax, 0x31 # bind systemcall code
        lea rsi, [rip + sockaddr_in] # load address of first byte of sockaddr_in to rsi
        mov rdx, 0x10 # size of sockaddr_in 2 + 2 + 4 + 8 = 16
        syscall


        # listen tell that sock ready to receive connections
        # lsiten syscall listen (int sockfd $rdi, int backlog rsi) return 1 if succeful
        mov rax, 0x32 # listen syscall code
        mov rsi, 0x0 # backlog is maximaum queue of pending connections make it 0 for now
        # rdi already contains sock fd
        syscall

        accept_request:
        # accept awaits until recevice connection
        # accept(sockfd in rdi , sockaddr_in of client , socklen of previous param) retunr connection fd
        mov rax, 0x2b # syscall code
        xor rsi, rsi # sockadd_in of connection keep it null for now
        xor rdx, rdx # size of sockadd_in it's zero
        mov rdi, r12
        syscall
        mov r13, rax

        # fork
        mov rax, 0x39
        syscall

        cmp rax, 0x0
        je handle_request

        # after writing close connection fd
        mov rax, 0x3
        mov rdi, r13
        syscall

        jmp accept_request

        handle_request:

        # close sockfd
        mov rax, 0x3
        mov rdi, r12
        syscall

        # read the request store it request_buffer
        mov rdi, r13
        mov rax, 0x0
        lea rsi, [rip + request_buffer]
        mov rdx, 0x2000
        syscall

        # parse the target file store it in target_file
        add rsi, 0x4 # jump the GET and spcae start from /
        lea rdi, [rip + target_file]
        xor rax, rax
        read_target:
        mov al, [rsi]
        cmp al, 0x20
        je continue
        mov [rdi], al
        inc rsi
        inc rdi
        jmp read_target

        continue:

        # open targeted file
        lea rdi, [rip + target_file]
        mov rsi, 0x0
        mov rax, 0x2
        syscall
        mov r14, rax

        # read from opend file fd
        mov rax, 0x0
        mov rdi, r14 # opened file fd
        lea rsi, [rip + file_content]
        mov rdx, 0xffff
        syscall
        mov r15, rax # r15 size of readed data


        # close opend file
        mov rax, 0x3
        syscall

        # write to connection (OK http response)
        # write( fd in rdi , msg pointer , size of msg)
        mov rax, 0x1
        mov rdi, r13
        lea rsi, [rip + response] # reponse address
        mov rdx, 0x13
        syscall

        # write to connection content of targeted file
        mov rax, 0x1
        # rdi already have connection fd
        lea rsi, [rip + file_content] # file content address
        mov rdx, r15
        syscall


        # after writing close connection fd
        mov rax, 0x3
        mov rdi, r13
        syscall

        # exit syscall
        mov rax, 0x3c
        mov rdi, 0x0
        syscall
