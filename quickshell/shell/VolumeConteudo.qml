// Conteúdo do volume: alto-falante, microfone e brilho em barras verticais lado
// a lado. Usado no painel (Volume.qml, SUPER + A) e no menu central (Central.qml).
//   h/l ←/→  escolher a barra     k/j ↑/↓  aumenta/diminui 5% (Shift: 1%)
//   m ou Espaço  muda/desmuta     0-9  vai direto para 0%…90%
// Mouse: arrastar ou rolar na barra; clique no ícone muta.
// Áudio direto do PipeWire; brilho pelo scripts/brightness (logind).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Item {
    id: vol

    property bool ativo: false
    property int sel: 0 // 0 alto-falante · 1 microfone · 2 brilho
    implicitHeight: conteudo.implicitHeight
    focus: true

    readonly property var saida: Pipewire.defaultAudioSink
    readonly property var entrada: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [vol.saida, vol.entrada] }

    // ── Brilho ───────────────────────────────────────────────────────────
    property string luz: ""      // /sys/class/backlight/<dispositivo>
    property int brilho: -1      // 0-100; -1 = sem tela com brilho ajustável
    property int brilhoMax: 1
    readonly property string scriptBrilho: Quickshell.env("HOME") + "/.config/quickshell/shell/scripts/brightness"
    Process {
        running: true
        command: ["sh", "-c", "ls -d /sys/class/backlight/* 2>/dev/null | head -1"]
        stdout: StdioCollector { onStreamFinished: vol.luz = text.trim() }
    }
    FileView { id: maxLuz; path: vol.luz ? vol.luz + "/max_brightness" : ""; onLoaded: vol.brilhoMax = parseInt(text()) || 1 }
    FileView {
        id: atualLuz
        path: vol.luz ? vol.luz + "/brightness" : ""
        onLoaded: if (!segurarBrilho.running) vol.brilho = Math.round(parseInt(text()) * 100 / vol.brilhoMax)
    }
    // O sysfs não avisa quando muda: relê enquanto está na tela
    Timer { running: vol.ativo && vol.luz !== ""; interval: 1000; repeat: true; triggeredOnStart: true; onTriggered: atualLuz.reload() }
    // Logo depois de mudar, não deixa a leitura antiga voltar a barra
    Timer { id: segurarBrilho; interval: 700 }
    function mudarBrilho(p) {
        p = Math.max(1, Math.min(100, Math.round(p)))
        brilho = p
        segurarBrilho.restart()
        Quickshell.execDetached([scriptBrilho, "set", String(p)])
    }

    // ── Barras ───────────────────────────────────────────────────────────
    readonly property var barras: [
        { nome: "Alto-falante", no: saida },
        { nome: "Microfone", no: entrada },
        { nome: "Brilho", no: null }
    ]
    function valor(i) {
        if (i === 2) return brilho / 100
        var n = barras[i].no
        return n && n.audio ? n.audio.volume : 0
    }
    function mudo(i) {
        if (i === 2) return false
        var n = barras[i].no
        return n && n.audio ? n.audio.muted : true
    }
    function existe(i) {
        if (i === 2) return brilho >= 0
        var n = barras[i].no
        return n !== null && n.audio !== null
    }
    function definir(i, v) {
        v = Math.max(0, Math.min(1, v))
        if (i === 2) { mudarBrilho(v * 100); return }
        var n = barras[i].no
        if (!n || !n.audio) return
        n.audio.volume = v
        if (n.audio.muted && v > 0) n.audio.muted = false
    }
    function somar(i, d) { definir(i, Math.round((valor(i) + d) * 100) / 100) }
    function alternarMudo(i) {
        var n = barras[i].no
        if (i !== 2 && n && n.audio) n.audio.muted = !n.audio.muted
    }
    function icone(i) {
        var v = valor(i)
        if (i === 0) return mudo(0) ? 0xf075f : v < 0.34 ? 0xf057f : v < 0.67 ? 0xf0580 : 0xf057e
        if (i === 1) return mudo(1) ? 0xf036d : 0xf036c
        return v < 0.34 ? 0xf00de : v < 0.67 ? 0xf00df : 0xf00e0
    }
    function nomeDispositivo(i) {
        var n = barras[i].no
        if (i === 2) return "Tela"
        if (!n) return "Nenhum"
        return n.nickname || n.description || n.name || ""
    }

    Keys.onPressed: function (e) {
        var passo = (e.modifiers & Qt.ShiftModifier) ? 0.01 : 0.05
        if (e.key === Qt.Key_H || e.key === Qt.Key_Left) sel = Math.max(0, sel - 1)
        else if (e.key === Qt.Key_L || e.key === Qt.Key_Right) sel = Math.min(2, sel + 1)
        else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) somar(sel, passo)
        else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) somar(sel, -passo)
        else if (e.key === Qt.Key_M || e.key === Qt.Key_Space) alternarMudo(sel)
        else if (e.key >= Qt.Key_0 && e.key <= Qt.Key_9) definir(sel, (e.key - Qt.Key_0) / 10)
        else return
        e.accepted = true
    }

    Column {
        id: conteudo
        width: parent.width
        spacing: 14

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            Repeater {
                model: 3
                Rectangle {
                    id: coluna
                    required property int index
                    readonly property bool escolhida: index === vol.sel
                    readonly property real v: vol.valor(index)
                    readonly property bool calado: vol.mudo(index)
                    width: 96
                    height: 300
                    radius: 18
                    opacity: vol.existe(index) ? 1 : 0.45
                    color: escolhida ? Tema.alfa(Tema.primaria, 0.12) : Tema.alfa(Tema.texto, 0.04)
                    border.width: escolhida ? 1 : 0
                    border.color: Tema.alfa(Tema.primaria, 0.55)

                    Text {
                        id: pct
                        y: 12
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: !vol.existe(coluna.index) ? "—" : coluna.calado ? "mudo" : Math.round(coluna.v * 100) + "%"
                        color: coluna.calado ? Tema.apagado : Tema.texto
                        font.family: Tema.fonte
                        font.pixelSize: 15
                        font.weight: Font.Bold
                    }

                    // Barra vertical (arrastar, clicar ou rolar)
                    Rectangle {
                        id: trilho
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: pct.bottom
                        anchors.topMargin: 10
                        anchors.bottom: botaoIcone.top
                        anchors.bottomMargin: 10
                        width: 40
                        radius: 14
                        color: Tema.alfa(Tema.texto, 0.08)
                        clip: true
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: parent.height * Math.min(1, coluna.v)
                            radius: 14
                            color: coluna.calado ? Tema.alfa(Tema.apagado, 0.5)
                                : coluna.index === 2 ? Tema.aviso : coluna.index === 1 ? Tema.terciaria : Tema.primaria
                            Behavior on height { NumberAnimation { duration: 90 } }
                        }
                        // Passou de 100% (PipeWire deixa ir além): marca no topo
                        Rectangle {
                            visible: coluna.v > 1.001
                            width: parent.width; height: 3
                            color: Tema.critico
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            function aplicar(my) { vol.sel = coluna.index; vol.definir(coluna.index, 1 - my / height) }
                            onPressed: function (ev) { aplicar(ev.y) }
                            onPositionChanged: function (ev) { if (pressed) aplicar(ev.y) }
                            onWheel: function (ev) { vol.sel = coluna.index; vol.somar(coluna.index, ev.angleDelta.y > 0 ? 0.05 : -0.05) }
                        }
                    }

                    // Ícone: muta (no brilho, só mostra)
                    Rectangle {
                        id: botaoIcone
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: nome.top
                        anchors.bottomMargin: 6
                        width: 40; height: 40; radius: 12
                        color: toqueIcone.containsMouse && coluna.index !== 2 ? Tema.alfa(Tema.primaria, 0.22) : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(vol.icone(coluna.index))
                            color: coluna.calado ? Tema.critico : coluna.escolhida ? Tema.primaria : Tema.texto
                            font.family: Tema.icones
                            font.pixelSize: 22
                        }
                        MouseArea {
                            id: toqueIcone
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: coluna.index !== 2 ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: { vol.sel = coluna.index; vol.alternarMudo(coluna.index) }
                        }
                    }
                    Text {
                        id: nome
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        text: vol.barras[coluna.index].nome
                        color: coluna.escolhida ? Tema.texto : Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }
        }

        // Dispositivo da barra escolhida
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: vol.barras[vol.sel].nome + " · " + vol.nomeDispositivo(vol.sel)
            color: Tema.apagado
            font.family: Tema.fonte
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "h/l escolher · j/k −/+ 5% (Shift 1%) · m mudo · 0-9 nível"
            color: Tema.alfa(Tema.apagado, 0.8)
            font.family: Tema.fonte
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
    }
}
