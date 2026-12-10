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
    readonly property color coatTop: Qt.tint(Theme.muted, Theme.alpha(Theme.blue, 0.12))
    readonly property color coatBottom: Qt.tint(coatTop, Theme.alpha(Theme.ink, 0.32))
    readonly property color blushColor: Qt.tint(Theme.secondary, Theme.alpha(Theme.muted, 0.3))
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
        "mrrp? mrow?",
        "zzz.",
        "so sleepy...",
        "my eyes are closed for a reason.",
        "wake me for treats.",
        "mrrp... nap...",
        "sleepy meow.",
        "dreaming of treats.",
        "just one more yawn."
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
            duration: Perf.eco ? 5200 : 3400
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: pet
            property: "breath"
            from: 1
            to: 0
            duration: Perf.eco ? 5200 : 3400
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

        Item {
            id: pose

            anchors.fill: parent
            rotation: (2 * pet.breath - 1) * 0.9
            transformOrigin: Item.Bottom

            Image {
                id: sprite

                width: 448
                height: 508
                source: Qt.resolvedUrl("textures/pusheen.png")
                visible: false
                smooth: true
                mipmap: true
            }

            ShaderEffect {
                readonly property real ratio: sprite.width / sprite.height

                x: Math.round((pose.width - width) / 2)
                y: Math.round((pose.height - height) / 2)
                width: Math.min(pose.width, pose.height * ratio)
                height: width / ratio

                property var source: sprite
                property color coatTop: pet.coatTop
                property color coatBottom: pet.coatBottom
                property color shade: Theme.ink
                property color blush: pet.blushColor
                property real blushAmount: 0.8

                fragmentShader: Qt.resolvedUrl("shaders/pusheen.frag.qsb")
            }
        }

        Item {
            id: doze

            x: 122
            y: -6
            opacity: pet.active && !pet.quoting ? 1 : 0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }

            Repeater {
                model: 3

                Text {
                    id: z

                    required property int index

                    x: index * 5
                    y: 8
                    opacity: 0
                    text: "z"
                    color: Theme.alpha(Theme.muted, 0.85)
                    font.family: Theme.sans
                    font.pixelSize: 11 + index * 4
                    font.weight: Font.Medium

                    SequentialAnimation {
                        running: pet.active
                        loops: Animation.Infinite

                        PauseAnimation {
                            duration: index * 1150
                        }

                        ParallelAnimation {
                            NumberAnimation {
                                target: z
                                property: "y"
                                from: 8
                                to: -16 + index * 3
                                duration: 3000
                                easing.type: Easing.InOutSine
                            }

                            SequentialAnimation {
                                NumberAnimation {
                                    target: z
                                    property: "opacity"
                                    from: 0
                                    to: 0.32 + index * 0.08
                                    duration: 700
                                    easing.type: Easing.OutCubic
                                }

                                PauseAnimation {
                                    duration: 1100
                                }

                                NumberAnimation {
                                    target: z
                                    property: "opacity"
                                    to: 0
                                    duration: 1200
                                    easing.type: Easing.InCubic
                                }
                            }
                        }

                        PauseAnimation {
                            duration: 900
                        }
                    }
                }
            }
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
