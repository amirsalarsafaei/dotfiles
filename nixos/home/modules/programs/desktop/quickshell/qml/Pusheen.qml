import QtQuick
import QtQuick.Shapes

Item {
    id: pet

    property real unit: 1
    property bool active: false
    property bool quoting: false
    property string quote: ""
    property real breath: 0

    readonly property color spark: Theme.heat
    readonly property var quips: [
        "meow.",
        "mrrp.",
        "mew.",
        "purrrrrr.",
        "mrow :3",
        "boop.",
        "pet me. now.",
        "i was told there would be treats.",
        "five more minutes.",
        "no thoughts. just purr.",
        "your code compiled. purr.",
        "i reviewed the diff. meow.",
        "i sat on the keyboard.",
        "hey. hey. hey. hey.",
        "this is my desktop now.",
        "i am a small cat with big plans.",
        "one more nap, then everything.",
        "you may pet the cat.",
        "purrhaps.",
        "meow before code.",
        "i found a warm spot.",
        "do not disturb. napping.",
        "the cursor moved. i chased it.",
        "mrrp? mrow?"
    ]

    signal activated

    width: 170 * unit
    height: 152 * unit

    function quip(): void {
        let next = quote;
        while (quips.length > 1 && next === quote)
            next = quips[Math.floor(Math.random() * quips.length)];
        quote = next;
        quoting = true;
        quoteHold.restart();
    }

    Timer {
        id: quoteHold

        interval: 8000
        onTriggered: pet.quoting = false
    }

    Timer {
        id: chatter

        interval: 9000
        repeat: true
        running: pet.active
        onTriggered: {
            pet.quip();
            interval = (Perf.eco ? 60000 : 26000) + Math.floor(Math.random() * (Perf.eco ? 90000 : 52000));
        }
    }

    SequentialAnimation {
        running: pet.active
        loops: Animation.Infinite

        NumberAnimation {
            target: pet
            property: "breath"
            from: 0
            to: 1
            duration: Perf.eco ? 4200 : 2600
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: pet
            property: "breath"
            from: 1
            to: 0
            duration: Perf.eco ? 4200 : 2600
            easing.type: Easing.InOutSine
        }
    }

    Item {
        id: art

        width: 170
        height: 152
        scale: pet.unit * (1 + 0.006 * pet.breath)
        transformOrigin: Item.TopLeft

        Rectangle {
            x: 40
            y: 145
            width: 90
            height: 7
            radius: 3.5
            color: Theme.alpha(Theme.ink, 0.5)
        }

        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl("textures/pusheen.png")
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }

        Shape {
            x: 146
            y: 10
            width: 18
            height: 18
            rotation: 8 * pet.breath

            ShapePath {
                strokeWidth: -1
                fillColor: pet.spark
                startX: 9
                startY: 0

                PathLine {
                    x: 10.9
                    y: 7.1
                }

                PathLine {
                    x: 18
                    y: 9
                }

                PathLine {
                    x: 10.9
                    y: 10.9
                }

                PathLine {
                    x: 9
                    y: 18
                }

                PathLine {
                    x: 7.1
                    y: 10.9
                }

                PathLine {
                    x: 0
                    y: 9
                }

                PathLine {
                    x: 7.1
                    y: 7.1
                }

                PathLine {
                    x: 9
                    y: 0
                }
            }
        }
    }

    Item {
        id: bubble

        readonly property bool shown: pet.quoting && pet.active

        x: Math.round(pet.width / 2 - width + 18 * pet.unit)
        y: Math.round(-height - 10 * pet.unit)
        width: bubbleRect.width
        height: bubbleRect.height
        opacity: shown ? 1 : 0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: 260
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            id: bubbleRect

            width: Math.min(300 * pet.unit, bubbleText.implicitWidth + 26 * pet.unit)
            height: bubbleText.implicitHeight + 18 * pet.unit
            radius: 10 * pet.unit
            color: Theme.alpha(Theme.ink, 0.82)
            border.color: Theme.alpha(Theme.line, 0.9)
            border.width: Math.max(1, pet.unit)
        }

        Text {
            id: bubbleText

            anchors.centerIn: bubbleRect
            width: bubbleRect.width - 22 * pet.unit
            text: pet.quote
            color: Theme.alpha(Theme.fgBright, 0.96)
            font.family: Theme.sans
            font.pixelSize: Math.max(10, 13 * pet.unit)
            font.weight: Font.Medium
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }

        Rectangle {
            x: bubbleRect.width - 26 * pet.unit
            y: bubbleRect.height - 5 * pet.unit
            width: 11 * pet.unit
            height: 11 * pet.unit
            rotation: 45
            color: Theme.alpha(Theme.ink, 0.82)
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: {
            pet.quip();
            pet.activated();
        }
    }
}
