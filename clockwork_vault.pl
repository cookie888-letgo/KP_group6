:- encoding(utf8).

% ============================================================
% clockwork_vault.pl —— 作业提交要求的 "game name.pl"
% 作业原文：ZIP 里要有 "game name.pl – source code"，
%          且必须有 start/0 作为入口并打印可用命令。
% 本文件只做一件事：找到并加载 game/main.pl。
% 运行方式：
%   swipl -q clockwork_vault.pl -g start
%   或在 SWI-Prolog 里  ?- start.
% ============================================================

:- prolog_load_context(directory, Dir),
   atomic_list_concat([Dir, '/game/main.pl'], Entry),
   ensure_loaded(Entry).
