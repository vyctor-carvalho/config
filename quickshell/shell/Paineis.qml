pragma Singleton
// Coordena os painéis da barra e o menu: só um aberto por vez (abrir um fecha o
// outro) e cada painel desce logo abaixo do item da barra que o abre.
//   Painel/janela:  onAbertoChanged: aberto ? Paineis.abriu(nome) : Paineis.fechou(nome)
//                   Connections { target: Paineis; function onAbertoChanged() { if (aberto && Paineis.aberto !== nome) fechar() } }
//   Posição:        Paineis.posicao(nome, largura, larguraDaTela, padrão)
// A barra (Barra.qml) responde a pedirCentros() com o centro de cada item.
import QtQuick
import Quickshell

Singleton {
    property string aberto: ""
    property var centros: ({}) // nome do painel -> x do centro do item na barra

    signal pedirCentros()

    function abriu(nome) {
        pedirCentros()
        aberto = nome
    }
    function fechou(nome) {
        if (aberto === nome) aberto = ""
    }
    function definirCentro(nome, x) {
        var m = Object.assign({}, centros)
        m[nome] = x
        centros = m
    }
    // Margem esquerda para centrar o painel abaixo do item (sem sair da tela)
    function posicao(nome, largura, tela, padrao) {
        var c = centros[nome]
        if (c === undefined || tela <= 0) return padrao
        return Math.round(Math.max(8, Math.min(tela - largura - 8, c - largura / 2)))
    }
}
