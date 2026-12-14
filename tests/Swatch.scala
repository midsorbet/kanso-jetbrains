import scala.math.{max, min, pow}

final case class Swatch(name: String, rgb: Int) {
  // Convert a color channel to linear light.
  private def channel(shift: Int): Double = {
    val value = ((rgb >> shift) & 0xff) / 255.0
    if (value <= 0.04045) value / 12.92
    else pow((value + 0.055) / 1.055, 2.4)
  }

  private lazy val luminance: Double =
    0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)

  def contrast(other: Swatch): Double = {
    val light = max(luminance, other.luminance)
    val dark = min(luminance, other.luminance)
    (light + 0.05) / (dark + 0.05)
  }
}

object Preview {
  def main(args: Array[String]): Unit = {
    val mist = Swatch("Mist", 0x22262D)
    val text = Swatch("Text", 0xC5C9C7)
    val ratio = text.contrast(mist)
    println(f"${text.name} on ${mist.name}: $ratio%.2f to 1")
  }
}
