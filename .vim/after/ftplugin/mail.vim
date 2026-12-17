" ==============================================================================
" ~/.vim/after/ftplugin/mail.vim
" Vim filetype settings for composing emails in Mutt.
"
" Automatically loaded whenever Vim edits a buffer with 'filetype=mail'
" (including Mutt's temporary composition files when edit_headers = yes).
" Tailored for plain-text netiquette and inline patches (e.g. OpenBSD lists).
" ==============================================================================

" ------------------------------------------------------------------------------
" Line Wrapping & Netiquette (72 Columns)
" ------------------------------------------------------------------------------
" Wrap prose lines at 72 characters per RFC 5322 / OpenBSD mailing list conventions,
" leaving room for '>' quote prefixes in replies without exceeding 80 columns.
setlocal textwidth=72

" Format options:
"   t : Auto-wrap text using textwidth
"   c : Auto-wrap comments/quoted lines, inserting the '>' quote leader automatically
"   q : Allow formatting of quoted paragraphs with 'gq'
"   l : Do not break existing long lines (such as URLs or diff lines) unless edited
"   n : Recognize numbered lists when formatting paragraphs
" Note: 'a' (auto-reflow paragraphs) is intentionally omitted so pasted code blocks,
"       log excerpts, and unified diffs are never silently mangled.
setlocal formatoptions=tcqln

" ------------------------------------------------------------------------------
" Indentation & Patch Safety
" ------------------------------------------------------------------------------
" Preserve literal Tab characters (noexpandtab) and UNIX LF line endings so
" inline unified diffs (cvs diff -uNp / got diff) and OpenBSD Makefiles stay valid.
setlocal noexpandtab
setlocal tabstop=8
setlocal shiftwidth=8
setlocal fileformat=unix

" ------------------------------------------------------------------------------
" Spell Checking & Visual Aids
" ------------------------------------------------------------------------------
" Enable interactive English spell checking for email prose
setlocal spell
setlocal spelllang=en_us

" Display a subtle ruler column at character 73 to visualize the wrap boundary
if exists('+colorcolumn')
    setlocal colorcolumn=73
endif

" Highlight stray trailing whitespace on non-signature lines (excluding the
" standard '-- ' RFC 3676 signature separator which requires a trailing space).
" Uses matchadd() + b:undo_ftplugin cleanup so highlighting does not leak to
" non-mail buffers opened later in the same window.
highlight default link MailTrailingSpace ErrorMsg
if exists('w:mail_trailing_ws_match')
    silent! call matchdelete(w:mail_trailing_ws_match)
endif
let w:mail_trailing_ws_match = matchadd('MailTrailingSpace', '\(^--\)\@<!\s\+$')

" ------------------------------------------------------------------------------
" Buffer-Local Helper Mappings (Patch-Safe Whitespace Cleanup)
" ------------------------------------------------------------------------------
" Strip trailing whitespace from email prose while preserving both:
"   1. The RFC 3676 signature delimiter ('-- '), and
"   2. Inline unified diff hunks (so single-space empty context lines ' ' and
"      patch lines in pasted git/got/cvs diffs are never corrupted).
if !exists('*s:StripMailWhitespace')
    function! s:StripMailWhitespace() abort
        let l:view = winsaveview()
        let l:in_hunk = 0
        let l:old_rem = 0
        let l:new_rem = 0
        let l:lnum = 1
        let l:last = line('$')

        while l:lnum <= l:last
            let l:line = getline(l:lnum)

            if l:in_hunk && (l:old_rem > 0 || l:new_rem > 0)
                if l:line =~# '^+'
                    let l:new_rem = max([0, l:new_rem - 1])
                elseif l:line =~# '^-'
                    let l:old_rem = max([0, l:old_rem - 1])
                elseif l:line =~# '^ ' || l:line ==# ''
                    let l:old_rem = max([0, l:old_rem - 1])
                    let l:new_rem = max([0, l:new_rem - 1])
                elseif l:line =~# '^\\ No newline at end of file'
                    " Keep hunk state unchanged
                else
                    let l:in_hunk = 0
                    let l:old_rem = 0
                    let l:new_rem = 0
                endif
                if l:in_hunk
                    if l:old_rem == 0 && l:new_rem == 0
                        let l:in_hunk = 0
                    endif
                    let l:lnum += 1
                    continue
                endif
            endif

            let l:hunk = matchlist(l:line, '^@@ -\(\d\+\)\%(,\(\d\+\)\)\? +\(\d\+\)\%(,\(\d\+\)\)\? @@')
            if !empty(l:hunk)
                let l:old_rem = empty(l:hunk[2]) ? 1 : str2nr(l:hunk[2])
                let l:new_rem = empty(l:hunk[4]) ? 1 : str2nr(l:hunk[4])
                let l:in_hunk = (l:old_rem > 0 || l:new_rem > 0) ? 1 : 0
                let l:lnum += 1
                continue
            endif

            " Preserve signature delimiter '-- ' and strip trailing whitespace elsewhere
            if l:line !=# '-- '
                let l:cleaned = substitute(l:line, '\s\+$', '', '')
                if l:cleaned !=# l:line
                    call setline(l:lnum, l:cleaned)
                endif
            endif

            let l:lnum += 1
        endwhile

        call winrestview(l:view)
    endfunction
endif

nnoremap <buffer> <silent> <Leader>w :<C-u>call <SID>StripMailWhitespace()<CR><C-l>

let b:undo_ftplugin = (exists('b:undo_ftplugin') ? b:undo_ftplugin . ' | ' : '')
            \ . 'setlocal textwidth< formatoptions< expandtab< tabstop< shiftwidth< fileformat< spell< spelllang< colorcolumn<'
            \ . ' | silent! nunmap <buffer> <Leader>w'
            \ . ' | if exists("w:mail_trailing_ws_match") | silent! call matchdelete(w:mail_trailing_ws_match) | unlet w:mail_trailing_ws_match | endif'
