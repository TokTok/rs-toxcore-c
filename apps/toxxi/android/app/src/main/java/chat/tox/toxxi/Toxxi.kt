// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright © 2026 The TokTok team.

package chat.tox.toxxi

/** toxxi runs in this process on its own thread and draws on a screen we copy (src/lib.rs). */
object Toxxi {
    init {
        System.loadLibrary("toxxi_android")
    }

    /** Number of integers per cell look: ARGB foreground, ARGB background, and style flags (matching `screen.rs`). */
    const val LOOK_INTS = 3

    // Style flags, as in `screen.rs`. The bits above them hold the width of the cell in columns.
    const val BOLD = 1
    const val ITALIC = 2
    const val UNDERLINE = 4
    const val CROSSED_OUT = 8
    const val CURSOR = 16
    const val WIDTH_SHIFT = 8

    // Special non-character key codes matching `key_code` in `lib.rs`.
    const val ENTER = -1
    const val BACKSPACE = -2
    const val DELETE = -3
    const val TAB = -4
    const val BACK_TAB = -5
    const val ESC = -6
    const val UP = -7
    const val DOWN = -8
    const val LEFT = -9
    const val RIGHT = -10
    const val HOME = -11
    const val END = -12
    const val PAGE_UP = -13
    const val PAGE_DOWN = -14
    const val INSERT = -15

    /** F1 to F12 are F1 - 1 to F1 - 11. */
    const val F1 = -21

    // Modifier bitflags matching crossterm KeyModifiers.
    const val SHIFT = 1
    const val CTRL = 2
    const val ALT = 4

    /** toxxi drew a new frame. Called on toxxi's thread. */
    @Volatile
    var screenListener: (() -> Unit)? = null

    /** Invoked on the toxxi thread for incoming friend messages or group mentions. */
    @Volatile
    var messageListener: ((chat: String, title: String, text: String) -> Unit)? = null

    /**
     * True when the input line is a normal chat message (allowing keyboard autocorrect), rather
     * than exact text like a command, chat name, or key.
     */
    @Volatile
    var writingMessage = false
        private set

    /** Invoked on the toxxi thread when writingMessage changes. */
    @Volatile
    var writingListener: (() -> Unit)? = null

    /** Invoked on the toxxi thread after toxxi saves state and exits. */
    @Volatile
    var exitListener: (() -> Unit)? = null

    // Called from lib.rs. These must return void, or JNI won't find them.

    @JvmStatic
    @Suppress("unused")
    private fun onScreenChanged() {
        screenListener?.invoke()
    }

    @JvmStatic
    @Suppress("unused")
    private fun onMessage(chat: String, title: String, text: String) {
        messageListener?.invoke(chat, title, text)
    }

    @JvmStatic
    @Suppress("unused")
    private fun onWriting(message: Boolean) {
        writingMessage = message
        writingListener?.invoke()
    }

    @JvmStatic
    @Suppress("unused")
    private fun onExit() {
        exitListener?.invoke()
    }

    /**
     * Starts toxxi once per process, with its profile and settings in [files]. On a linked account,
     * the other devices show this device as [device]. Later calls do nothing and return false.
     */
    @JvmStatic
    external fun start(files: String, downloads: String, pictures: String, device: String, rows: Int, cols: Int): Boolean

    @JvmStatic
    external fun resize(rows: Int, cols: Int)

    /** Presses a key with modifiers. The key is a code point, or one of the keys above. */
    @JvmStatic
    external fun key(code: Int, modifiers: Int)

    /** Scroll chat history down (or up when lines is negative). */
    @JvmStatic
    external fun scroll(lines: Int)

    /** Switch to the chat window identified by `chat` from `onMessage`. */
    @JvmStatic
    external fun show(chat: String)

    /** Request an immediate state save because Android can terminate the process without warning. */
    @JvmStatic
    external fun save()

    /**
     * Copies the screen as a rows × cols grid, writing cell styling into looks (LOOK_INTS per
     * cell) and text offsets into starts (ending with the total string length).
     */
    @JvmStatic
    external fun snapshot(rows: Int, cols: Int, looks: IntArray, starts: IntArray): String?
}
