// Leitura de CPU, memória e bateria para o painel do sistema e o menu central.
// Só lê enquanto `ativo` (na tela): /proc/stat e /proc/meminfo a cada 1,5 s;
// a bateria vem do UPower (avisa sozinha quando muda).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Item {
    id: rec

    property bool ativo: false
    property real cpu: 0          // 0-100
    property int nucleos: 0
    property real memTotal: 0     // kB
    property real memLivre: 0     // kB (disponível)
    readonly property real memUsada: memTotal - memLivre
    readonly property real mem: memTotal > 0 ? memUsada * 100 / memTotal : 0

    readonly property var bat: UPower.displayDevice
    readonly property bool temBateria: bat !== null && bat.ready && bat.isLaptopBattery
    readonly property real bateria: temBateria ? bat.percentage * 100 : 0
    readonly property bool carregando: temBateria && (bat.state === UPowerDeviceState.Charging || bat.state === UPowerDeviceState.PendingCharge)
    readonly property bool cheia: temBateria && bat.state === UPowerDeviceState.FullyCharged
    readonly property string situacaoBateria: !temBateria ? "Sem bateria"
        : cheia ? "Carregada"
        : carregando ? (bat.timeToFull > 0 ? "Carregando · cheia em " + duracao(bat.timeToFull) : "Carregando")
        : bat.timeToEmpty > 0 ? "Na bateria · " + duracao(bat.timeToEmpty) + " restantes" : "Na bateria"

    function duracao(s) {
        var h = Math.floor(s / 3600), m = Math.round((s % 3600) / 60)
        return h > 0 ? h + " h " + (m < 10 ? "0" : "") + m : m + " min"
    }
    function gb(kb) { return (kb / 1048576).toFixed(1).replace(".", ",") + " GB" }

    property var anterior: null // [ocupado, total] da leitura passada
    FileView {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            var linhas = text().split("\n")
            var c = linhas[0].trim().split(/\s+/).slice(1).map(Number)
            var ocioso = c[3] + (c[4] || 0)
            var total = c.reduce(function (a, b) { return a + b }, 0)
            if (rec.anterior) {
                var dt = total - rec.anterior[1]
                if (dt > 0) rec.cpu = Math.max(0, Math.min(100, (dt - (ocioso - rec.anterior[0])) * 100 / dt))
            }
            rec.anterior = [ocioso, total]
            rec.nucleos = linhas.filter(function (l) { return /^cpu\d/.test(l) }).length
        }
    }
    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: {
            var t = text()
            var tot = /MemTotal:\s+(\d+)/.exec(t), liv = /MemAvailable:\s+(\d+)/.exec(t)
            if (tot) rec.memTotal = Number(tot[1])
            if (liv) rec.memLivre = Number(liv[1])
        }
    }
    Timer {
        running: rec.ativo
        interval: 1500
        repeat: true
        triggeredOnStart: true
        onTriggered: { stat.reload(); meminfo.reload() }
    }
}
