// Executed by IDEA's ideScript command inside the disposable Xvfb guest.
import com.google.gson.Gson
import com.intellij.codeInsight.daemon.DaemonCodeAnalyzer
import com.intellij.codeInsight.daemon.impl.DaemonCodeAnalyzerImpl
import com.intellij.ide.actions.QuickChangeLookAndFeel
import com.intellij.ide.projectView.ProjectView
import com.intellij.ide.ui.LafManager
import com.intellij.lang.annotation.HighlightSeverity
import com.intellij.openapi.application.ApplicationManager
import com.intellij.openapi.editor.colors.EditorColorsManager
import com.intellij.openapi.editor.colors.TextAttributesKey
import com.intellij.openapi.editor.ex.EditorSettingsExternalizable
import com.intellij.openapi.editor.markup.AnalyzingType
import com.intellij.openapi.fileEditor.FileEditorManager
import com.intellij.openapi.fileEditor.OpenFileDescriptor
import com.intellij.openapi.project.ProjectManager
import com.intellij.openapi.vfs.LocalFileSystem
import com.intellij.openapi.wm.ToolWindowManager
import com.intellij.openapi.wm.WindowManager
import com.intellij.ui.FileColorManager
import java.awt.Robot
import java.awt.event.ActionListener
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import javax.imageio.ImageIO
import javax.swing.Timer
import javax.swing.UIManager

def sample = ProjectManager.getInstance().openProjects.find { it.name == 'kanso-jetbrains' }
def palette = new Gson().fromJson(new File(sample.basePath, 'palette/kanso.json').text, Map)
def app = ApplicationManager.getApplication()
def projectFile = { path -> LocalFileSystem.getInstance().refreshAndFindFileByPath("${sample.basePath}/$path") }
def tabs = ['palette/kanso.json', 'tests/themes.groovy'].collect(projectFile)
def file = projectFile('tests/Swatch.scala')
def laf = LafManager.getInstance()
def robot = new Robot()
def checkColor = { label, color, expected ->
    def actual = String.format('#%06X', color.RGB & 0xFFFFFF)
    assert actual == expected.toUpperCase() : "$label: expected $expected, found $actual"
}

// IDEA skips editors that are still loading when it refreshes the color scheme.
def files = FileEditorManager.getInstance(sample)
def frame = WindowManager.getInstance().getFrame(sample)
app.invokeAndWait({ frame.bounds = frame.graphicsConfiguration.bounds } as Runnable)

def loaded = new CountDownLatch(2)
app.invokeAndWait({
    assert file.fileType.name == 'Scala'
    FileColorManager.getInstance(sample).setEnabled(false)
    EditorSettingsExternalizable.getInstance().setBlinkCaret(false)
    def tree = ToolWindowManager.getInstance(sample).getToolWindow('Project')
    tree.stretchWidth(frame.width.intdiv(4) - tree.component.width)
    tabs.each { files.openFile(it, false) }
    def editor = files.openTextEditor(new OpenFileDescriptor(sample, file), true)
    editor.caretModel.moveToOffset(editor.document.getLineEndOffset(11))
    ProjectView.getInstance(sample).selectCB(null, file, false).doWhenDone({ loaded.countDown() } as Runnable)
    files.runWhenLoaded(editor, { loaded.countDown() } as Runnable)
} as Runnable)
assert loaded.await(30, TimeUnit.SECONDS) : 'The editor or project tree did not finish loading'

palette.themes.each { key, roles ->
    // The inspection widget updates asynchronously, even after the daemon finishes.
    def highlighted = new CountDownLatch(1)
    def ready = new Timer(100, {
        if (DaemonCodeAnalyzer.getInstance(sample).isAllAnalysisFinished() &&
                files.selectedTextEditor.markupModel.currentStatus.analyzingType == AnalyzingType.COMPLETE) {
            highlighted.countDown()
        }
    } as ActionListener)
    def id = "kanso-${key}"
    def name = "Kanso ${key.capitalize()}"
    try {
        app.invokeAndWait({
            // The last flag suppresses the editor scheme change. Leave it off, as in the UI.
            QuickChangeLookAndFeel.switchLafAndUpdateUI(laf, laf.findLaf(id), false, false, false)
            ready.start()
        } as Runnable)
        assert highlighted.await(60, TimeUnit.SECONDS) : 'Scala highlighting did not finish'
    } finally {
        ready.stop()
    }
    robot.waitForIdle()
    def bounds
    app.invokeAndWait({
        assert laf.currentUIThemeLookAndFeel.id == id
        assert EditorColorsManager.getInstance().globalScheme.displayName == name
        def editor = files.selectedTextEditor
        assert editor.virtualFile == file
        def errors = DaemonCodeAnalyzerImpl.getHighlights(editor.document, HighlightSeverity.ERROR, sample)
        assert errors.empty : errors*.description
        def scheme = editor.colorsScheme
        checkColor('Editor background', scheme.defaultBackground, roles.ui.bg)
        checkColor('Editor foreground', scheme.defaultForeground, roles.ui.fg)
        checkColor('Scala keyword', scheme.getAttributes(TextAttributesKey.find('Scala Keyword')).foregroundColor, roles.syn.keyword)
        checkColor('Editor tabs', UIManager.getColor('EditorTabs.background'), roles.ui.bg)
        checkColor('Tool window', UIManager.getColor('ToolWindow.background'), roles.ui.bg)
        checkColor('Frame', UIManager.getColor('MainWindow.background'), roles.ui.bg_dim)
        def brand = key == 'pearl' ? palette.palette.pearlBlue4 : palette.palette.blue2
        checkColor('Selected button', UIManager.getColor('ToolWindow.Button.selectedBackground'), brand)
        bounds = frame.bounds
    } as Runnable)
    ImageIO.write(robot.createScreenCapture(bounds), 'png', new File("/home/alice/${key}.png"))
}
