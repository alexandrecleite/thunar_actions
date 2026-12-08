#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
uca2nemo.py - Converte um arquivo uca.xml (Ações Personalizadas do Thunar)
para ações do Nemo (.nemo_action).

Uso:
    uca2nemo.py [caminho/do/uca.xml]

Sem argumento, procura ./uca.xml e ~/.config/Thunar/uca.xml; se não achar,
pergunta o caminho (zenity, se disponível, ou terminal).

No final pergunta se você quer:
  1) um ARQUIVO ÚNICO com todas as ações (para copiar uma por uma depois), ou
  2) UM ARQUIVO .nemo_action PARA CADA ação.
Os arquivos são gerados na pasta ONDE VOCÊ EXECUTOU o script.
"""

import os
import re
import shutil
import subprocess
import sys
import unicodedata
import xml.etree.ElementTree as ET

HOME = os.path.expanduser("~")
TITULO = "Conversor Thunar → Nemo"
NOME_ARQ_UNICO = "nemo_actions_unico.txt"

# ---------------------------------------------------------------- interface

def tem_gui():
    return bool(shutil.which("zenity")) and bool(
        os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY"))


def zenity(*args):
    r = subprocess.run(["zenity", *args], capture_output=True, text=True)
    return r.returncode, r.stdout.strip()


def aviso(msg):
    print(msg)


def erro_fatal(msg):
    print("ERRO: " + msg, file=sys.stderr)
    if tem_gui():
        zenity("--error", "--title=" + TITULO, "--text=" + msg, "--width=450")
    sys.exit(1)


def achar_xml():
    if len(sys.argv) > 1:
        return os.path.expanduser(sys.argv[1])
    for cand in (os.path.join(os.getcwd(), "uca.xml"),
                 os.path.join(HOME, ".config", "Thunar", "uca.xml")):
        if os.path.isfile(cand):
            return cand
    if tem_gui():
        rc, out = zenity("--file-selection", "--title=Selecione o uca.xml do Thunar",
                         "--file-filter=*.xml")
        if rc != 0 or not out:
            sys.exit(1)
        return out
    try:
        return os.path.expanduser(input("Caminho do arquivo uca.xml: ").strip())
    except (EOFError, KeyboardInterrupt):
        sys.exit(1)


def parse_numeros(txt, maximo):
    achados = set()
    for parte in re.split(r"[,\s;]+", txt.strip()):
        if not parte:
            continue
        m = re.fullmatch(r"(\d+)(?:-(\d+))?", parte)
        if not m:
            continue
        a = int(m.group(1))
        b = int(m.group(2) or a)
        achados.update(range(max(1, a), min(maximo, b) + 1))
    return achados


def GLib_escape(txt):
    """Escapa o texto para o markup do zenity (&, <, >)."""
    return txt.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def selecionar_acoes(acoes, caminho=""):
    """Mostra todas marcadas; o usuário desmarca as que NÃO quer converter."""
    if tem_gui():
        op_todas = "Começar com TODAS marcadas (depois desmarco as que não quero)"
        op_nenhuma = "Começar com NENHUMA marcada (depois marco só as que quero)"
        rc, ini = zenity("--list", "--title=" + TITULO,
                         "--text=<b>%d ações encontradas</b> em %s\n\n"
                         "Como deseja iniciar a lista de ações?"
                         % (len(acoes), GLib_escape(os.path.basename(caminho))),
                         "--column=Opção", op_todas, op_nenhuma,
                         "--width=560", "--height=260")
        if rc != 0 or not ini:
            return None
        marcado = "TRUE" if ini == op_todas else "FALSE"
        texto = ("%d ações encontradas.\nTodas começam marcadas. "
                 "DESMARQUE as que NÃO deseja converter:" % len(acoes)
                 if marcado == "TRUE" else
                 "%d ações encontradas.\nNenhuma começa marcada. "
                 "MARQUE as que deseja converter:" % len(acoes))
        args = ["--list", "--checklist", "--title=" + TITULO,
                "--text=" + texto,
                "--column=Converter", "--column=Nº", "--column=Ação",
                "--hide-column=2", "--print-column=2", "--separator=,",
                "--width=560", "--height=620"]
        for i, a in enumerate(acoes, 1):
            args += [marcado, str(i), a["name"] or "(sem nome)"]
        rc, out = zenity(*args)
        if rc != 0:
            return None
        escolhidos = {int(x) for x in out.split(",") if x.strip().isdigit()}
        return [a for i, a in enumerate(acoes, 1) if i in escolhidos]
    print("Ações encontradas:")
    for i, a in enumerate(acoes, 1):
        print("  %2d) %s" % (i, a["name"]))
    try:
        r = input("\nNúmeros das ações que NÃO quer converter "
                  "(ex.: 2,5,8-10; Enter = converter todas): ")
    except (EOFError, KeyboardInterrupt):
        return None
    fora = parse_numeros(r, len(acoes))
    return [a for i, a in enumerate(acoes, 1) if i not in fora]


def perguntar_modo():
    opc1 = "Gerar UM ARQUIVO ÚNICO com todas as ações (copiar uma por uma depois)"
    opc2 = "Gerar UM ARQUIVO .nemo_action PARA CADA ação (na pasta atual)"
    if tem_gui():
        rc, out = zenity("--list", "--title=" + TITULO,
                         "--text=Como deseja gerar as ações do Nemo?",
                         "--column=Opção", opc1, opc2,
                         "--width=620", "--height=280")
        if rc != 0 or not out:
            return None
        return 1 if out == opc1 else 2
    print("\nComo deseja gerar as ações do Nemo?")
    print("  1) " + opc1)
    print("  2) " + opc2)
    while True:
        try:
            r = input("Escolha [1/2] (Enter cancela): ").strip()
        except (EOFError, KeyboardInterrupt):
            return None
        if r in ("1", "2"):
            return int(r)
        if r == "":
            return None

# --------------------------------------------------------------- conversão

# Tokens do Thunar -> tokens do Nemo (conversão textual, comandos sem shell)
TOKENS_TEXTO = {"f": "%F", "F": "%F", "n": "%f", "N": "%F",
                "d": "%P", "D": "%P", "u": "%U", "U": "%U"}
TOKENS_UM_ARQ = set("fndu")      # tokens que valem para UM arquivo só
TOKENS_THUNAR = set("fFnNdDuU")
TOKENS_NEMO_OK = set("FfPUeDdpN")
RE_BASH_C = re.compile(r"^\s*(?:/usr/bin/|/bin/)?(?:ba)?sh\s+-c\b")
RE_XFCE_TERM = re.compile(r"^\s*xfce4-terminal\s+(?:-x|-e|--execute)\s+(.+)$", re.S)
RE_XFCE = re.compile(r"\b(exo-open|xfce4-[\w-]+|xfconf-query|thunar)\b")


RE_EXO_TERM = re.compile(r"^\s*exo-open\s+--working-directory\s+(%[fFdD])\s+--launch\s+TerminalEmulator\s*$")
RE_PKEXEC_THUNAR = re.compile(r"\bpkexec\s+thunar\b")
RE_THUNAR_WORD = re.compile(r"(?<![\w/-])thunar(?![\w-])")


def adaptar_para_nemo(cmd, avisos):
    """Troca ferramentas do XFCE/Thunar por equivalentes do Nemo. Devolve (cmd, terminal)."""
    terminal = False
    cmd = cmd.strip()
    m = RE_XFCE_TERM.match(cmd)            # xfce4-terminal -x CMD -> CMD + Terminal=true
    if m:
        cmd, terminal = m.group(1).strip(), True
    m = RE_EXO_TERM.match(cmd)             # abrir terminal numa pasta
    if m:
        cmd = "bash -c 'cd \"$1\" && exec \"${SHELL:-bash}\"' _ " + m.group(1)
        terminal = True
    if RE_PKEXEC_THUNAR.search(cmd):       # abrir como root
        cmd = RE_PKEXEC_THUNAR.sub(
            "pkexec env DISPLAY=$DISPLAY XAUTHORITY=${XAUTHORITY:-$HOME/.Xauthority} nemo", cmd)
    cmd = RE_THUNAR_WORD.sub("nemo", cmd)
    return cmd, terminal


def expandir_til(cmd):
    # Mantém portátil: "~/" vira $HOME/ (resolvido na hora de executar, em qualquer
    # máquina/usuário). Como o Nemo não usa shell, isso força o encapsulamento em bash -c.
    return re.sub(r"(?<![^\s='\"])~/", "$HOME/", cmd)


def precisa_shell(cmd):
    """True se o comando usa recursos de shell (pipe, redirecionamento, $(...))."""
    estado = ""
    i = 0
    while i < len(cmd):
        c = cmd[i]
        if estado == "'":
            if c == "'":
                estado = ""
        else:
            if c == "\\":
                i += 2
                continue
            if c == "$" or c == "`":
                return True
            if estado == "" and c in "|<>&;":
                return True
            if c == "'" and estado == "":
                estado = "'"
            elif c == '"':
                estado = '"' if estado == "" else ""
        i += 1
    return False


def converter_para_shell(cmd):
    """
    Troca os tokens do Thunar por variáveis de shell e devolve
    (corpo_do_script, variaveis_usadas, usa_lista).
    Respeita o estado de aspas para a substituição ficar sempre segura.
    """
    out = []
    estado = ""
    usadas = set()
    lista = False
    i = 0
    while i < len(cmd):
        c = cmd[i]
        if c == "%" and i + 1 < len(cmd) and cmd[i + 1] in TOKENS_THUNAR:
            t = cmd[i + 1]
            if t in "FN":
                lista = True
                alvo = '"$@"' if estado == "" else ("$*" if estado == '"' else "'\"$@\"'")
            else:
                v = {"f": "f", "n": "n", "d": "f_dir", "D": "f_dir", "u": "f", "U": "f"}[t]
                v = "d" if v == "f_dir" else v
                usadas.add(v)
                if estado == "":
                    alvo = '"$%s"' % v
                elif estado == '"':
                    alvo = "${%s}" % v
                else:
                    alvo = "'\"$%s\"'" % v
            out.append(alvo)
            i += 2
            continue
        if estado == "'":
            if c == "'":
                estado = ""
        else:
            if c == "\\" and i + 1 < len(cmd):
                out.append(c + cmd[i + 1])
                i += 2
                continue
            if c == "'" and estado == "":
                estado = "'"
            elif c == '"':
                estado = '"' if estado == "" else ""
        out.append(c)
        i += 1
    return "".join(out), usadas, lista


def montar_exec(cmd, avisos):
    cmd = expandir_til(cmd.strip())

    if RE_XFCE.search(cmd):
        avisos.append((True, "o comando usa ferramentas do XFCE/Thunar (%s); "
                       "talvez precise trocar por equivalentes no seu ambiente."
                       % ", ".join(sorted(set(RE_XFCE.findall(cmd))))))
    if re.search(r"%N", cmd):
        avisos.append((False, "%N (nomes dos arquivos) não existe no Nemo; foi trocado por %F "
                       "(caminhos completos). Confirme se o script aceita caminhos."))

    if RE_BASH_C.match(cmd) or not precisa_shell(cmd):
        # Conversão textual simples (o Nemo faz a substituição dos tokens e aspas)
        novo = re.sub(r"%([fFnNdDuU])", lambda m: TOKENS_TEXTO[m.group(1)], cmd)
        exec_final = novo
    else:
        # Nemo não usa shell: pipes, $(...) e redirecionamentos exigem bash -c
        corpo, usadas, lista = converter_para_shell(cmd)
        pref = ""
        if usadas:
            pref = 'f="$1"; '
            if "n" in usadas:
                pref += 'n="${f##*/}"; '
            if "d" in usadas:
                pref += 'd="${f%/*}"; '
        script = (pref + corpo).replace("'", "'\\''")
        exec_final = "bash -c '%s' _ %%F" % script
        avisos.append((False, "o comando usa recursos de shell (pipe, redirecionamento ou $(...)); "
                       "foi encapsulado em 'bash -c'."))

    restantes = set(re.findall(r"%([A-Za-z])", exec_final))
    suspeitos = restantes - TOKENS_NEMO_OK
    if suspeitos:
        avisos.append((True, "tokens não reconhecidos no comando: " +
                       ", ".join("%" + s for s in sorted(suspeitos)) + " (revisar)."))
    return exec_final


def parse_range(r):
    r = (r or "").strip()
    if r in ("", "*"):
        return 1, 10 ** 9
    m = re.fullmatch(r"(\d+)-(\d*)", r)
    if m:
        return int(m.group(1)), int(m.group(2)) if m.group(2) else 10 ** 9
    if r.isdigit():
        return int(r), int(r)
    return 1, 10 ** 9


def definir_selecao(cmd, rng, avisos):
    mn, mx = parse_range(rng)
    toks = set(re.findall(r"%([fFnNdDuU])", cmd))
    um_so = bool(toks & TOKENS_UM_ARQ) and not (toks & set("FN"))
    if mn >= 2:
        if mx < 10 ** 6:
            avisos.append((False, "o Thunar limitava a seleção a %d-%d itens; o Nemo "
                           "não limita o máximo (Selection=m)." % (mn, mx)))
        return "m"
    if um_so:
        if mx > 1:
            avisos.append((False, "no Thunar o comando rodava uma vez para cada arquivo "
                           "selecionado; no Nemo a ação só aparece com 1 item "
                           "selecionado (Selection=s)."))
        return "s"
    if mx == 1:
        return "s"
    return "notnone"


def extensoes_de_patterns(patterns):
    """Devolve (lista_ext | None se qualquer, relaxado, nao_suportados)."""
    exts, relaxado, nao = [], False, []
    for p in (patterns or "").split(";"):
        p = p.strip()
        if not p:
            continue
        if p == "*":
            return None, False, []
        m = re.fullmatch(r"\*?\.([^.*?\[\]]+)", p)
        if m:
            e = m.group(1).lower()
        else:
            partes = p.rsplit(".", 1)
            if len(partes) == 2 and re.fullmatch(r"[\w+-]+", partes[1]):
                e = partes[1].lower()
                relaxado = True
            else:
                nao.append(p)
                continue
        if e not in exts:
            exts.append(e)
    return exts, relaxado, nao


def definir_filtro(acao, avisos):
    """Devolve a linha 'Extensions=...' ou 'Mimetypes=...'."""
    patterns = acao["patterns"]
    exts, relaxado, nao = extensoes_de_patterns(patterns)

    if exts is not None:                     # padrões específicos
        if nao:
            avisos.append((True, "padrões não convertidos: " + "; ".join(nao)))
        if relaxado:
            avisos.append((False, "o Thunar filtrava por nome de arquivo exato (%s); "
                           "no Nemo o filtro ficou só pela extensão." % patterns))
        if exts:
            return "Extensions=" + ";".join(exts) + ";"
        avisos.append((True, "não foi possível converter os padrões; usando qualquer arquivo."))
        return "Extensions=any;"

    f = acao["flags"]
    D, A, I, O, T, V = (f[k] for k in ("directories", "audio", "image",
                                      "other", "text", "video"))
    todos_arq = A and I and O and T and V
    if not any((D, A, I, O, T, V)) or (D and todos_arq):
        return "Extensions=any;"
    if todos_arq:
        return "Extensions=nodirs;"
    if D and not any((A, I, O, T, V)):
        return "Extensions=dir;"
    if O:
        avisos.append((False, "o Thunar filtrava por tipo ('outros arquivos' + alguns tipos); "
                       "o Nemo não tem equivalente exato, então o filtro ficou mais amplo."))
        return "Extensions=any;" if D else "Extensions=nodirs;"
    mimes = []
    if D:
        mimes.append("inode/directory")
    if A:
        mimes.append("audio/*")
    if I:
        mimes.append("image/*")
    if V:
        mimes.append("video/*")
    if T:
        mimes.append("text/*")
    return "Mimetypes=" + ";".join(mimes) + ";"


def slug(nome):
    s = unicodedata.normalize("NFKD", nome)
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = re.sub(r"[^A-Za-z0-9]+", "_", s).strip("_").lower()
    return s or "acao"


def ler_acoes(caminho):
    try:
        raiz = ET.parse(caminho).getroot()
    except (ET.ParseError, OSError) as e:
        erro_fatal("Não consegui ler o XML:\n%s" % e)
    acoes = []
    for a in raiz.findall("action"):
        def t(tag):
            el = a.find(tag)
            return (el.text or "").strip() if el is not None else ""
        acoes.append({
            "name": t("name"), "icon": t("icon"), "submenu": t("submenu"),
            "uid": t("unique-id"), "command": t("command"),
            "description": t("description"), "range": t("range"),
            "patterns": t("patterns") or "*",
            "flags": {
                "directories": a.find("directories") is not None,
                "audio": a.find("audio-files") is not None,
                "image": a.find("image-files") is not None,
                "other": a.find("other-files") is not None,
                "text": a.find("text-files") is not None,
                "video": a.find("video-files") is not None,
            },
        })
    return acoes


def converter(acao):
    avisos = []
    cmd = acao["command"]
    cmd, terminal = adaptar_para_nemo(cmd, avisos)
    exec_final = montar_exec(cmd, avisos)
    selecao = definir_selecao(cmd, acao["range"], avisos)
    filtro = definir_filtro(acao, avisos)

    linhas = []
    for critico, av in avisos:          # só avisos que podem impedir a ação de funcionar
        if critico:
            linhas.append("# AVISO: " + av)
    linhas.append("[Nemo Action]")
    linhas.append("Name=" + acao["name"])
    if acao["description"]:
        linhas.append("Comment=" + acao["description"])
    linhas.append("Exec=" + exec_final.replace("\n", " "))
    if acao["icon"]:
        linhas.append("Icon-Name=" + acao["icon"])
    linhas.append("Selection=" + selecao)
    linhas.append(filtro)
    linhas.append("Quote=double")
    linhas.append("Terminal=" + ("true" if terminal else "false"))
    return "\n".join(linhas) + "\n", avisos


def main():
    caminho = achar_xml()
    if not os.path.isfile(caminho):
        erro_fatal("Arquivo não encontrado:\n%s" % caminho)

    acoes = ler_acoes(caminho)
    if not acoes:
        erro_fatal("Nenhuma <action> encontrada em:\n%s" % caminho)

    print("%d ações encontradas em %s\n" % (len(acoes), caminho))
    acoes = selecionar_acoes(acoes, caminho)
    if acoes is None:
        print("Cancelado.")
        return
    if not acoes:
        erro_fatal("Nenhuma ação selecionada.")

    usados = {}
    itens = []   # (nome_arquivo, texto, avisos, nome_acao)
    for a in acoes:
        texto, avisos = converter(a)
        base = slug(a["name"])
        n = usados.get(base, 0) + 1
        usados[base] = n
        nome_arq = (base if n == 1 else "%s_%d" % (base, n)) + ".nemo_action"
        itens.append((nome_arq, texto, avisos, a["name"]))

    modo = perguntar_modo()
    if modo is None:
        print("Cancelado.")
        return

    destino = os.getcwd()
    if modo == 1:
        saida = os.path.join(destino, NOME_ARQ_UNICO)
        with open(saida, "w", encoding="utf-8") as f:
            f.write("\n".join(texto for _, texto, _, _ in itens))
        resumo = "Arquivo único gerado:\n%s" % saida
    else:
        for nome_arq, texto, _, _ in itens:
            with open(os.path.join(destino, nome_arq), "w", encoding="utf-8") as f:
                f.write(texto)
        resumo = "%d arquivos .nemo_action gerados em:\n%s" % (len(itens), destino)

    com_aviso = [(n, [m for c, m in av if c]) for _, _, av, n in itens
                 if any(c for c, _ in av)]
    n_criticos = sum(1 for _, _, av, _ in itens if any(c for c, _ in av))
    print(resumo)
    if com_aviso:
        print("\nAções que podem não funcionar sem ajuste manual (marcadas com '# AVISO'):")
        for nome, av in com_aviso:
            print("  - %s" % nome)
            for x in av:
                print("      * " + x)
    print("\nPara instalar: copie os .nemo_action para ~/.local/share/nemo/actions/ "
          "e execute 'nemo -q'.")

    if tem_gui():
        extra = ("\n\n%d ação(ões) com aviso de que pode não funcionar "
                 "(comentário '# AVISO' no arquivo)." % n_criticos
                 if n_criticos else "")
        zenity("--info", "--title=" + TITULO, "--text=" + resumo + extra, "--width=480")


if __name__ == "__main__":
    main()
