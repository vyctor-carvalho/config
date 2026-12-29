// Tokens de acesso do GitHub e do GitLab na barra do GNOME (ícone do git ao lado do Tiling Shell).
// Mesmo cofre do painel do Quickshell no NixOS (quickshell/shell/Tokens.qml):
//   - o token fica no chaveiro (Secret Service, atributos app=tokens-git e id);
//   - nome, conta, escopo e permissão ficam em ~/.local/share/tokens-git/tokens.json.
// Copiar ou apagar pede a senha do usuário (3 tentativas; errou as 3, espera 1 minuto).
// Instalada por link: ~/.local/share/gnome-shell/extensions/tokens-git@vyctor-carvalho
import GObject from 'gi://GObject';
import GLib from 'gi://GLib';
import Gio from 'gi://Gio';
import St from 'gi://St';
import Clutter from 'gi://Clutter';
import Secret from 'gi://Secret?version=1';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
import * as ModalDialog from 'resource:///org/gnome/shell/ui/modalDialog.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const APP = 'tokens-git';
const PASTA = GLib.build_filenamev([GLib.get_user_data_dir(), APP]);
const ARQUIVO = GLib.build_filenamev([PASTA, 'tokens.json']);
const LIMPAR_EM = 45; // segundos até tirar o token da área de transferência
const MAX_TENTATIVAS = 3;
const ESPERA = 60; // segundos bloqueado depois de errar a senha 3 vezes
const CHKPWD = '/usr/sbin/unix_chkpwd'; // o mesmo verificador do pam_unix (login)

const ICONE = {
    copiar: '\u{f018f}', apagar: '\u{f0a7a}', mais: '\u{f0415}',
    geral: '\u{f059f}', projeto: '\u{f0ccf}', leitura: '\u{f0208}', escrita: '\u{f03eb}', ambos: '\u{f04e6}',
};
const PROVEDORES = {
    github: {nome: 'GitHub', host: 'github.com'},
    gitlab: {nome: 'GitLab', host: 'gitlab.com'},
};
const PERMISSOES = {leitura: 'Leitura', escrita: 'Escrita', ambos: 'Leitura e escrita'};

const ESQUEMA = Secret.Schema.new('org.tokens-git.Token', Secret.SchemaFlags.DONT_MATCH_NAME, {
    app: Secret.SchemaAttributeType.STRING,
    id: Secret.SchemaAttributeType.STRING,
    provedor: Secret.SchemaAttributeType.STRING,
    host: Secret.SchemaAttributeType.STRING,
    usuario: Secret.SchemaAttributeType.STRING,
});

// ── Dados ───────────────────────────────────────────────────────────────────
function ler() {
    try {
        const [, bytes] = GLib.file_get_contents(ARQUIVO);
        const lista = JSON.parse(new TextDecoder().decode(bytes));
        return Array.isArray(lista) ? lista : [];
    } catch {
        return [];
    }
}

function gravar(lista) {
    GLib.mkdir_with_parents(PASTA, 0o700);
    Gio.File.new_for_path(ARQUIVO).replace_contents(
        new TextEncoder().encode(JSON.stringify(lista, null, 2)), null, false,
        Gio.FileCreateFlags.PRIVATE | Gio.FileCreateFlags.REPLACE_DESTINATION, null);
}

function guardarSegredo(item, token) {
    return new Promise((ok, falha) => {
        Secret.password_store(ESQUEMA,
            {app: APP, id: item.id, provedor: item.provedor, host: item.host, usuario: item.usuario},
            Secret.COLLECTION_DEFAULT, `Token ${item.provedor} · ${item.usuario}@${item.host} · ${item.nome}`,
            token, null, (_o, res) => {
                try {
                    Secret.password_store_finish(res);
                    ok();
                } catch (e) {
                    falha(e);
                }
            });
    });
}

function lerSegredo(id) {
    return new Promise((ok, falha) => {
        Secret.password_lookup(ESQUEMA, {app: APP, id}, null, (_o, res) => {
            try {
                ok(Secret.password_lookup_finish(res));
            } catch (e) {
                falha(e);
            }
        });
    });
}

function apagarSegredo(id) {
    return new Promise(ok => {
        Secret.password_clear(ESQUEMA, {app: APP, id}, null, (_o, res) => {
            try {
                Secret.password_clear_finish(res);
            } catch {}
            ok();
        });
    });
}

function conferirSenha(senha) {
    return new Promise(ok => {
        try {
            const p = Gio.Subprocess.new([CHKPWD, GLib.get_user_name(), 'nonull'],
                Gio.SubprocessFlags.STDIN_PIPE | Gio.SubprocessFlags.STDOUT_SILENCE |
                Gio.SubprocessFlags.STDERR_SILENCE);
            // O unix_chkpwd só lê a senha terminada em byte nulo (como o pam_unix manda)
            const bytes = new TextEncoder().encode(senha);
            const entrada = new Uint8Array(bytes.length + 1);
            entrada.set(bytes);
            p.communicate_async(new GLib.Bytes(entrada), null, (proc, res) => {
                try {
                    proc.communicate_finish(res);
                    ok(proc.get_successful());
                } catch {
                    ok(false);
                }
            });
        } catch {
            ok(false);
        }
    });
}

function novoId() {
    return GLib.uuid_string_random().replace(/-/g, '').slice(0, 12);
}

// ── Peças da interface ──────────────────────────────────────────────────────
function rotulo(texto, classe) {
    const l = new St.Label({text: texto, style_class: classe, y_align: Clutter.ActorAlign.CENTER});
    return l;
}

// Pasta da extensão (ícones), definida no enable()
let pastaExt = '';

// Logo do GitHub ou do GitLab (SVG em icons/, centralizado de verdade)
function iconeMarca(provedor, tamanho) {
    const arquivo = GLib.build_filenamev([pastaExt, 'icons', `${PROVEDORES[provedor] ? provedor : 'github'}.svg`]);
    return new St.Icon({gicon: Gio.FileIcon.new(Gio.File.new_for_path(arquivo)), icon_size: tamanho,
        x_align: Clutter.ActorAlign.CENTER, y_align: Clutter.ActorAlign.CENTER});
}

// Grupo de botões em que só um fica marcado (provedor, escopo, permissão)
function grupo(opcoes, inicial, aoMudar) {
    const caixa = new St.BoxLayout({style_class: 'tokens-git-grupo'});
    const botoes = {};
    const marcar = valor => {
        for (const [v, b] of Object.entries(botoes)) {
            if (v === valor) b.add_style_pseudo_class('checked');
            else b.remove_style_pseudo_class('checked');
        }
        aoMudar(valor);
    };
    for (const o of opcoes) {
        const linha = new St.BoxLayout({style_class: 'tokens-git-opcao-linha'});
        linha.add_child(o.marca ? iconeMarca(o.marca, 16) : rotulo(o.icone, 'tokens-git-glifo'));
        linha.add_child(rotulo(o.nome, 'tokens-git-opcao-texto'));
        const b = new St.Button({style_class: 'button tokens-git-opcao', child: linha, can_focus: true});
        b.connect('clicked', () => marcar(o.valor));
        botoes[o.valor] = b;
        caixa.add_child(b);
    }
    marcar(inicial);
    return caixa;
}

function campo(titulo, entrada) {
    const caixa = new St.BoxLayout({vertical: true, style_class: 'tokens-git-campo', x_expand: true});
    caixa.add_child(rotulo(titulo, 'tokens-git-titulo-campo'));
    caixa.add_child(entrada);
    return caixa;
}

// ── Diálogo da senha ────────────────────────────────────────────────────────
const DialogoSenha = GObject.registerClass(
class DialogoSenha extends ModalDialog.ModalDialog {
    _init(texto, rotuloAcao, aoAcertar, aoEsgotar) {
        super._init({styleClass: 'tokens-git-dialogo'});
        this._tentativas = MAX_TENTATIVAS;
        this._aoAcertar = aoAcertar;
        this._aoEsgotar = aoEsgotar;

        this.contentLayout.add_child(rotulo('Confirme sua senha', 'tokens-git-dialogo-titulo'));
        const t = rotulo(texto, 'tokens-git-dialogo-texto');
        t.clutter_text.line_wrap = true;
        this.contentLayout.add_child(t);

        this._entrada = new St.PasswordEntry({hint_text: 'Senha', can_focus: true});
        this._entrada.clutter_text.connect('activate', () => this._conferir());
        this.contentLayout.add_child(this._entrada);

        this._estado = rotulo(this._restam(), 'tokens-git-dica');
        this.contentLayout.add_child(this._estado);

        this.setButtons([
            {label: 'Cancelar', action: () => this.close(), key: Clutter.KEY_Escape},
            {label: rotuloAcao, action: () => this._conferir(), default: true},
        ]);
        this.setInitialKeyFocus(this._entrada);
    }

    _restam() {
        return this._tentativas === 1 ? '1 tentativa' : `${this._tentativas} tentativas`;
    }

    async _conferir() {
        const senha = this._entrada.get_text();
        if (!senha || this._conferindo)
            return;
        this._conferindo = true;
        this._entrada.set_text('');
        this._estado.text = 'Conferindo…';
        const certa = await conferirSenha(senha);
        this._conferindo = false;
        if (certa) {
            this.close();
            this._aoAcertar();
            return;
        }
        this._tentativas -= 1;
        if (this._tentativas <= 0) {
            this.close();
            this._aoEsgotar();
            return;
        }
        this._estado.text = `Senha incorreta. ${this._tentativas === 1 ? 'Resta 1 tentativa.' : `Restam ${this._tentativas} tentativas.`}`;
        this._estado.add_style_class_name('tokens-git-erro');
    }
});

// ── Diálogo de novo token ───────────────────────────────────────────────────
const DialogoNovo = GObject.registerClass(
class DialogoNovo extends ModalDialog.ModalDialog {
    _init(aoSalvar) {
        super._init({styleClass: 'tokens-git-dialogo'});
        this._aoSalvar = aoSalvar;
        this._d = {provedor: 'github', escopo: 'geral', permissao: 'ambos'};

        this.contentLayout.add_child(rotulo('Novo token', 'tokens-git-dialogo-titulo'));
        this.contentLayout.add_child(rotulo('Fica no chaveiro do sistema, nunca em arquivo', 'tokens-git-dica'));

        this._usuario = new St.Entry({hint_text: 'seu usuário', can_focus: true, x_expand: true});
        this._host = new St.Entry({text: PROVEDORES.github.host, can_focus: true, x_expand: true});
        this._projeto = new St.Entry({hint_text: 'grupo/repositorio', can_focus: true});
        this._nome = new St.Entry({hint_text: 'ex.: notebook do trabalho', can_focus: true});
        this._token = new St.PasswordEntry({hint_text: 'ghp_… ou github_pat_…', can_focus: true});

        this.contentLayout.add_child(campo('Onde', grupo(
            Object.entries(PROVEDORES).map(([v, p]) => ({valor: v, nome: p.nome, marca: v})),
            'github', v => this._escolherProvedor(v))));

        const linha = new St.BoxLayout({style_class: 'tokens-git-linha'});
        linha.add_child(campo('Usuário da conta', this._usuario));
        linha.add_child(campo('Servidor', this._host));
        this.contentLayout.add_child(linha);

        this._campoProjeto = campo('Projeto', this._projeto);
        this.contentLayout.add_child(campo('Vale para', grupo([
            {valor: 'geral', nome: 'Geral', icone: ICONE.geral},
            {valor: 'projeto', nome: 'Um projeto', icone: ICONE.projeto},
        ], 'geral', v => {
            this._d.escopo = v;
            this._campoProjeto.visible = v === 'projeto';
        })));
        this.contentLayout.add_child(this._campoProjeto);
        this._campoProjeto.visible = false;

        this.contentLayout.add_child(campo('Permissão', grupo([
            {valor: 'leitura', nome: 'Leitura', icone: ICONE.leitura},
            {valor: 'escrita', nome: 'Escrita', icone: ICONE.escrita},
            {valor: 'ambos', nome: 'Ambos', icone: ICONE.ambos},
        ], 'ambos', v => (this._d.permissao = v))));

        this.contentLayout.add_child(campo('Nome (opcional)', this._nome));
        this.contentLayout.add_child(campo('Token', this._token));

        this._erro = rotulo('', 'tokens-git-dica tokens-git-erro');
        this._erro.visible = false;
        this.contentLayout.add_child(this._erro);

        for (const e of [this._usuario, this._host, this._projeto, this._nome, this._token])
            e.clutter_text.connect('activate', () => this._salvar());

        this.setButtons([
            {label: 'Cancelar', action: () => this.close(), key: Clutter.KEY_Escape},
            {label: 'Salvar', action: () => this._salvar(), default: true},
        ]);
        this.setInitialKeyFocus(this._usuario);
    }

    _escolherProvedor(v) {
        const atual = this._host?.get_text().trim();
        // Troca o servidor só se ainda for o padrão (GitLab próprio fica)
        if (this._host && (!atual || atual === PROVEDORES[this._d.provedor].host))
            this._host.set_text(PROVEDORES[v].host);
        this._d.provedor = v;
        if (this._usuario)
            this._usuario.hint_text = `seu usuário no ${PROVEDORES[v].nome}`;
        if (this._token)
            this._token.hint_text = v === 'github' ? 'ghp_… ou github_pat_…' : 'glpat-…';
    }

    _falhar(msg) {
        this._erro.text = msg;
        this._erro.visible = true;
    }

    async _salvar() {
        if (this._salvando)
            return;
        const token = this._token.get_text().trim();
        const usuario = this._usuario.get_text().trim();
        const projeto = this._projeto.get_text().trim();
        const host = this._host.get_text().trim().replace(/^https?:\/\//, '').replace(/\/+$/, '') ||
            PROVEDORES[this._d.provedor].host;
        if (!usuario)
            return this._falhar('Diga o usuário da conta.');
        if (this._d.escopo === 'projeto' && !projeto)
            return this._falhar('Diga o projeto (ex.: grupo/repositorio).');
        if (!token)
            return this._falhar('Cole o token.');

        const item = {
            id: novoId(),
            nome: this._nome.get_text().trim() || (this._d.escopo === 'projeto' ? projeto : host),
            provedor: this._d.provedor,
            host,
            usuario,
            escopo: this._d.escopo,
            projeto: this._d.escopo === 'projeto' ? projeto : '',
            permissao: this._d.permissao,
            criado: GLib.DateTime.new_now_local().format('%Y-%m-%d'),
        };
        this._salvando = true;
        try {
            await guardarSegredo(item, token);
        } catch (e) {
            this._salvando = false;
            return this._falhar(`O chaveiro recusou: ${e.message}`);
        }
        const lista = ler();
        lista.push(item);
        gravar(lista);
        this.close();
        this._aoSalvar(item);
    }
});

// ── Ícone e menu na barra ───────────────────────────────────────────────────
const Indicador = GObject.registerClass(
class Indicador extends PanelMenu.Button {
    _init(pasta) {
        super._init(0.5, 'Tokens do git');
        // Ícone simbólico (SVG): centralizado e com a cor do tema, como os outros da barra
        this._icone = Gio.FileIcon.new(Gio.File.new_for_path(GLib.build_filenamev([pasta, 'icons', 'git-symbolic.svg'])));
        this._bloqueadoAte = 0;
        this._timers = new Set();
        this.add_child(new St.Icon({gicon: this._icone, style_class: 'system-status-icon'}));
        this.menu.actor.add_style_class_name('tokens-git-menu');
        this.menu.connect('open-state-changed', (_m, aberto) => {
            if (aberto)
                this._montar();
        });
        this._montar();
    }

    _montar() {
        this.menu.removeAll();
        const lista = ler();

        const topo = new PopupMenu.PopupBaseMenuItem({reactive: false, can_focus: false});
        const textos = new St.BoxLayout({vertical: true, x_expand: true});
        textos.add_child(rotulo('Tokens de acesso', 'tokens-git-titulo'));
        textos.add_child(rotulo(lista.length
            ? `${lista.length} ${lista.length === 1 ? 'token guardado' : 'tokens guardados'} no chaveiro`
            : 'Nenhum token guardado ainda', 'tokens-git-dica'));
        topo.add_child(new St.Icon({gicon: this._icone, icon_size: 24, style_class: 'tokens-git-icone-topo',
            y_align: Clutter.ActorAlign.CENTER}));
        topo.add_child(textos);
        const linhaAdd = new St.BoxLayout();
        linhaAdd.add_child(rotulo(ICONE.mais, 'tokens-git-glifo'));
        linhaAdd.add_child(rotulo(' Adicionar', ''));
        const adicionar = new St.Button({style_class: 'button default tokens-git-botao', child: linhaAdd, can_focus: true,
            y_align: Clutter.ActorAlign.CENTER});
        adicionar.connect('clicked', () => {
            this.menu.close();
            new DialogoNovo(item => Main.notify('Token salvo', `«${item.nome}» está no chaveiro.`)).open();
        });
        topo.add_child(adicionar);
        this.menu.addMenuItem(topo);

        if (lista.length)
            this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        for (const t of lista)
            this.menu.addMenuItem(this._cartao(t));
    }

    _cartao(t) {
        const item = new PopupMenu.PopupBaseMenuItem({reactive: false, can_focus: false, style_class: 'tokens-git-item'});

        const marca = new St.Bin({style_class: `tokens-git-marca tokens-git-marca-${t.provedor}`,
            child: iconeMarca(t.provedor, 20), y_align: Clutter.ActorAlign.CENTER});
        item.add_child(marca);

        const textos = new St.BoxLayout({vertical: true, x_expand: true, style_class: 'tokens-git-textos'});
        textos.add_child(rotulo(t.nome, 'tokens-git-nome'));
        textos.add_child(rotulo(`@${t.usuario}  ·  ${t.host}`, 'tokens-git-dica'));
        const chips = new St.BoxLayout({style_class: 'tokens-git-chips'});
        chips.add_child(rotulo(t.escopo === 'projeto' ? `${ICONE.projeto} ${t.projeto}` : `${ICONE.geral} Geral`, 'tokens-git-chip'));
        chips.add_child(rotulo(PERMISSOES[t.permissao] || t.permissao, 'tokens-git-chip'));
        textos.add_child(chips);
        textos.add_child(rotulo('●●●●●●●●●●●●●●●●', 'tokens-git-pontos'));
        item.add_child(textos);

        for (const [acao, icone, classe] of [['copiar', ICONE.copiar, ''], ['remover', ICONE.apagar, 'tokens-git-perigo']]) {
            const b = new St.Button({style_class: `button tokens-git-acao ${classe}`, can_focus: true,
                child: rotulo(icone, 'tokens-git-glifo'), y_align: Clutter.ActorAlign.CENTER});
            b.connect('clicked', () => this._pedirSenha(acao, t));
            item.add_child(b);
        }
        return item;
    }

    _pedirSenha(acao, t) {
        this.menu.close();
        const falta = Math.ceil((this._bloqueadoAte - Date.now()) / 1000);
        if (falta > 0) {
            Main.notify('Tokens do git', `Senha errada ${MAX_TENTATIVAS} vezes. Tente de novo em ${falta} s.`);
            return;
        }
        const copiar = acao === 'copiar';
        new DialogoSenha(
            `Digite a senha do seu usuário para ${copiar ? 'copiar' : 'apagar'} «${t.nome}».`,
            copiar ? 'Copiar' : 'Apagar',
            () => (copiar ? this._copiar(t) : this._remover(t)),
            () => {
                this._bloqueadoAte = Date.now() + ESPERA * 1000;
                Main.notify('Tokens do git', `Senha errada ${MAX_TENTATIVAS} vezes: cancelado. Tente de novo em 1 minuto.`);
            }).open();
    }

    async _copiar(t) {
        let token = null;
        try {
            token = await lerSegredo(t.id);
        } catch (e) {
            Main.notify('Tokens do git', `Não deu para ler o chaveiro: ${e.message}`);
            return;
        }
        if (!token) {
            Main.notify('Tokens do git', `«${t.nome}» não está no chaveiro.`);
            return;
        }
        const area = St.Clipboard.get_default();
        area.set_text(St.ClipboardType.CLIPBOARD, token);
        Main.notify('Token copiado', `«${t.nome}» sai da área de transferência em ${LIMPAR_EM} s.`);
        const id = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, LIMPAR_EM, () => {
            this._timers.delete(id);
            area.get_text(St.ClipboardType.CLIPBOARD, (_c, texto) => {
                if (texto === token)
                    area.set_text(St.ClipboardType.CLIPBOARD, '');
            });
            return GLib.SOURCE_REMOVE;
        });
        this._timers.add(id);
    }

    async _remover(t) {
        await apagarSegredo(t.id);
        gravar(ler().filter(x => x.id !== t.id));
        Main.notify('Token apagado', `«${t.nome}» saiu do chaveiro.`);
    }

    destroy() {
        for (const id of this._timers)
            GLib.source_remove(id);
        this._timers.clear();
        super.destroy();
    }
});

export default class TokensGit extends Extension {
    enable() {
        pastaExt = this.path;
        this._indicador = new Indicador(this.path);
        // posição 1 da direita: ao lado do ícone do Tiling Shell
        Main.panel.addToStatusArea(this.uuid, this._indicador, 1, 'right');
    }

    disable() {
        this._indicador?.destroy();
        this._indicador = null;
    }
}
