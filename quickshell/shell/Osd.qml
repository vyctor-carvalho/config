// Aviso na tela ao mudar volume ou brilho: uma pílula embaixo, no centro, que
// some sozinha depois de 1,5 s. O volume é acompanhado direto do PipeWire
// (vale para qualquer jeito de mudar); o brilho chega pelo atalho:
//   quickshell -c shell ipc call osd brilho <0-100>
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire

Scope {
    id: osd

    property string icone: ""
    property real valor: 0 // 0 a 1 (volume pode passar de 1)
    property bool mudo: false
    property bool aberto: false
    property bool pronto: false // ignora o volume lido ao iniciar

    function mostrar(ic, v, m) {
        icone = ic
        valor = v
        mudo = m
        aberto = true
        fechar.restart()
    }

    function glifo(c) {
        return String.fromCodePoint(c)
    }

    // ── Volume (PipeWire) ────────────────────────────────────────────────
    readonly property var saida: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [osd.saida] }

    Connections {
        target: osd.saida ? osd.saida.audio : null
        function onVolumeChanged() { osd.mostrarVolume() }
        function onMutedChanged() { osd.mostrarVolume() }
    }

    function mostrarVolume() {
        if (!pronto || !saida || !saida.audio)
            return
        var v = saida.audio.volume
        var m = saida.audio.muted
        var ic = m ? 0xF075F : v < 0.34 ? 0xF057F : v < 0.67 ? 0xF0580 : 0xF057E
        mostrar(glifo(ic), v, m)
    }

    Timer { interval: 1500; running: true; onTriggered: osd.pronto = true }
    Timer { id: fechar; interval: 1500; onTriggered: osd.aberto = false }

    // ── Brilho (chamado pelo atalho) ─────────────────────────────────────
    IpcHandler {
        target: "osd"
        function brilho(pct: int): void {
            osd.mostrar(osd.glifo(0xF00E0), pct / 100, false)
        }
    }

    // ── Janela ───────────────────────────────────────────────────────────
    PanelWindow {
        visible: pilula.opacity > 0
        anchors.bottom: true
        margins.bottom: 90
        implicitWidth: 320
        implicitHeight: 58
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-osd"
        mask: Region {} // não pega cliques

        Rectangle {
            id: pilula
            width: parent.width
            height: parent.height
            radius: height / 2
            color: Tema.alfa(Tema.fundo, 0.88)
            border.color: Tema.alfa(Tema.primaria, 0.45)
            border.width: 1
            opacity: osd.aberto ? 1 : 0
            y: osd.aberto ? 0 : 16
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on y { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

            Row {
                anchors.centerIn: parent
                spacing: 14

                Text {
                    width: 26
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignHCenter
                    text: osd.icone
                    color: osd.mudo ? Tema.apagado : Tema.primaria
                    font.family: Tema.icones
                    font.pixelSize: 22
                }

                // Barra
                Rectangle {
                    width: 190
                    height: 8
                    radius: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: Tema.alfa(Tema.texto, 0.15)
                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        width: parent.width * Math.min(1, osd.valor)
                        color: osd.mudo ? Tema.apagado : Tema.primaria
                        Behavior on width { NumberAnimation { duration: 120 } }
                    }
                }

                Text {
                    width: 40
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(osd.valor * 100)
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
