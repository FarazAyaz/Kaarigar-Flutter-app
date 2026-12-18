const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const {
  parseCnicText,
  parseCnicFrontText,
  parseCnicBackText,
  scanCnicImages,
  terminateTesseractWorker,
  maskCnic,
} = require('../src/services/cnicOcr.service');

test('CNIC Front/Back Parser: never confuses Name with Father Name, extracts Gender, CNIC, Dates, and Back Address', () => {
  // Realistic noisy Tesseract output with Urdu glyphs/pipes beside labels
  const frontText = `
    ISLAMIC REPUBLIC OF PAKISTAN
    PAKISTAN National Identity Card
    Name | نام
    Muhammad Usama Tariq
    Father Name | ولدیت
    Tariq Mehmood
    Gender | جنس   Country of Stay
    M              Pakistan
    Identity Number
    61101-4829103-7
    Date of Birth
    14.08.1993
    Date of Issue
    20.06.2020
    Date of Expiry
    20.06.2030
  `;

  const backText = `
    Present Address
    House 14, Street 6, Sector G-10/2, Islamabad
    Permanent Address
    Tehsil & District Rawalpindi
    Registrar General of Pakistan
    61101-4829103-7
  `;

  const front = parseCnicFrontText(frontText);
  assert.equal(front.fullName, 'Muhammad Usama Tariq');
  assert.equal(front.fatherOrHusbandName, 'Tariq Mehmood');
  assert.equal(front.gender, 'Male');
  assert.equal(front.cnicNumber, '61101-4829103-7');
  assert.equal(front.dateOfBirth, '14/08/1993');
  assert.equal(front.issueDate, '20/06/2020');
  assert.equal(front.expiryDate, '20/06/2030');

  const back = parseCnicBackText(backText);
  assert.ok(back.address && back.address.includes('G-10/2'));

  // Combined parseCnicText preserves all fields cleanly
  const merged = parseCnicText(`${frontText}\n${backText}`);
  assert.equal(merged.fullName, 'Muhammad Usama Tariq');
  assert.equal(merged.fatherOrHusbandName, 'Tariq Mehmood');
  assert.equal(merged.cnicNumber, '61101-4829103-7');
  assert.equal(merged.nadraVerified, false);
});

test('CNIC Parser: rejects alphabetic words disguised as noisy CNIC and never fabricates missing fields', () => {
  const noisy = `
    ISSUE-1234567-A
    Country of Stay
    Pakistan
  `;
  const parsed = parseCnicText(noisy);
  assert.equal(parsed.cnicNumber, null);
  assert.equal(parsed.fullName, null);
  assert.equal(parsed.fatherOrHusbandName, null);
  assert.equal(parsed.dateOfBirth, null);
  assert.equal(parsed.nadraVerified, false);
  assert.equal(maskCnic('61101-4829103-7'), '61101-*******-7');
});

test('Tesseract.js Live OCR: tests realistic CNIC front, back, rotated, blurry, and unrelated images', async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'kaarigar-cnic-test-'));
  const frontPath = path.join(tmpDir, 'cnic_front.png');
  const backPath = path.join(tmpDir, 'cnic_back.png');
  const rotatedPath = path.join(tmpDir, 'cnic_front_rotated.png');
  const blurryPath = path.join(tmpDir, 'cnic_blurry.png');
  const unrelatedPath = path.join(tmpDir, 'unrelated.png');

  // Generate safe synthetic test CNIC images via Python Pillow (no real person data)
  const pyScript = `
from PIL import Image, ImageDraw, ImageFont, ImageFilter

def load_font(sz):
    for p in [r"C:\\Windows\\Fonts\\arial.ttf", r"C:\\Windows\\Fonts\\segoeui.ttf"]:
        try:
            return ImageFont.truetype(p, sz)
        except Exception:
            pass
    return ImageFont.load_default()

f_title = load_font(22)
f_lbl = load_font(18)
f_val = load_font(24)

# 1. Synthetic Pakistani CNIC Front
im = Image.new("RGB", (900, 560), (248, 250, 248))
d = ImageDraw.Draw(im)
d.rectangle([0, 0, 900, 68], fill=(15, 118, 110))
d.text((28, 20), "PAKISTAN  National Identity Card", fill=(255, 255, 255), font=f_title)
d.text((40, 95), "Name", fill=(80, 80, 80), font=f_lbl)
d.text((40, 122), "Test Worker Ali", fill=(10, 10, 10), font=f_val)
d.text((40, 175), "Father Name", fill=(80, 80, 80), font=f_lbl)
d.text((40, 202), "Tariq Mehmood", fill=(10, 10, 10), font=f_val)
d.text((40, 255), "Gender", fill=(80, 80, 80), font=f_lbl)
d.text((40, 282), "M", fill=(10, 10, 10), font=f_val)
d.text((40, 330), "Identity Number", fill=(80, 80, 80), font=f_lbl)
d.text((40, 357), "61101-1234567-1", fill=(10, 10, 10), font=f_val)
d.text((40, 420), "Date of Birth", fill=(80, 80, 80), font=f_lbl)
d.text((40, 447), "15.05.1992", fill=(10, 10, 10), font=f_val)
d.text((340, 420), "Date of Issue", fill=(80, 80, 80), font=f_lbl)
d.text((340, 447), "10.01.2021", fill=(10, 10, 10), font=f_val)
d.text((640, 420), "Date of Expiry", fill=(80, 80, 80), font=f_lbl)
d.text((640, 447), "10.01.2031", fill=(10, 10, 10), font=f_val)
im.save(r"${frontPath}")

# 2. Slightly rotated (4 degrees) front image
rot = im.rotate(4, expand=True, fillcolor=(248, 250, 248))
rot.save(r"${rotatedPath}")

# 3. Synthetic Pakistani CNIC Back
im_b = Image.new("RGB", (900, 560), (248, 250, 248))
db = ImageDraw.Draw(im_b)
db.text((40, 60), "Present Address", fill=(80, 80, 80), font=f_lbl)
db.text((40, 92), "House 14 Street 6 Sector G-10/2 Islamabad", fill=(10, 10, 10), font=f_val)
db.text((40, 180), "Permanent Address", fill=(80, 80, 80), font=f_lbl)
db.text((40, 212), "Rawalpindi", fill=(10, 10, 10), font=f_val)
db.text((40, 320), "Identity Number", fill=(80, 80, 80), font=f_lbl)
db.text((40, 350), "61101-1234567-1", fill=(10, 10, 10), font=f_val)
im_b.save(r"${backPath}")

# 4. Blurry / unreadable image
blur = im.filter(ImageFilter.GaussianBlur(radius=22))
blur.save(r"${blurryPath}")

# 5. Unrelated landscape image (no CNIC text)
unrel = Image.new("RGB", (640, 480), (135, 206, 235))
du = ImageDraw.Draw(unrel)
du.rectangle([0, 340, 640, 480], fill=(34, 197, 94))
du.ellipse([480, 40, 560, 120], fill=(253, 224, 71))
unrel.save(r"${unrelatedPath}")
`;

  try {
    execFileSync('python', ['-c', pyScript], { stdio: 'pipe' });

    // A. Front + Back together
    const fullScan = await scanCnicImages({
      frontFilePath: frontPath,
      backFilePath: backPath,
    });
    assert.equal(fullScan.fullName, 'Test Worker Ali');
    assert.equal(fullScan.fatherOrHusbandName, 'Tariq Mehmood');
    assert.equal(fullScan.cnicNumber, '61101-1234567-1');
    assert.equal(fullScan.gender, 'Male');
    assert.equal(fullScan.dateOfBirth, '15/05/1992');
    assert.equal(fullScan.issueDate, '10/01/2021');
    assert.equal(fullScan.expiryDate, '10/01/2031');
    assert.ok(fullScan.address && fullScan.address.includes('G-10/2'));
    assert.equal(fullScan.nadraVerified, false);

    // B. Slightly rotated front image
    const rotScan = await scanCnicImages({ frontFilePath: rotatedPath });
    assert.equal(rotScan.cnicNumber, '61101-1234567-1');
    assert.equal(rotScan.fullName, 'Test Worker Ali');
    assert.equal(rotScan.fatherOrHusbandName, 'Tariq Mehmood');

    // C. Blurry image -> must NOT invent CNIC or name
    const blurScan = await scanCnicImages({ frontFilePath: blurryPath });
    assert.equal(blurScan.cnicNumber, null);
    assert.equal(blurScan.fullName, null);
    assert.ok(blurScan.warnings.length > 0);

    // D. Unrelated image -> must NOT invent CNIC or name
    const unrelScan = await scanCnicImages({ frontFilePath: unrelatedPath });
    assert.equal(unrelScan.cnicNumber, null);
    assert.equal(unrelScan.fullName, null);
    assert.ok(unrelScan.warnings.length > 0);

    // E. Missing front file -> throws clear error
    await assert.rejects(
      () => scanCnicImages({ frontFilePath: path.join(tmpDir, 'does_not_exist.png') }),
      /missing/i
    );
  } finally {
    await terminateTesseractWorker();
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('Tesseract.js Live OCR: synthetic CNIC extracts exact Full Name (Imran Ahmed) and Father Name (Abdul Rauf)', async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'kaarigar-cnic-imran-'));
  const imgPath = path.join(tmpDir, 'imran_cnic.png');

  const pyScript = `
from PIL import Image, ImageDraw, ImageFont
im = Image.new("RGB", (900, 560), (248, 250, 248))
d = ImageDraw.Draw(im)
f_lbl = ImageFont.truetype(r"C:\\Windows\\Fonts\\arial.ttf", 20)
f_val = ImageFont.truetype(r"C:\\Windows\\Fonts\\arial.ttf", 26)
d.text((40, 40), "PAKISTAN National Identity Card", fill=(10, 10, 10), font=f_lbl)
d.text((40, 100), "Name", fill=(70, 70, 70), font=f_lbl)
d.text((40, 130), "Imran Ahmed", fill=(10, 10, 10), font=f_val)
d.text((40, 190), "Father Name", fill=(70, 70, 70), font=f_lbl)
d.text((40, 220), "Abdul Rauf", fill=(10, 10, 10), font=f_val)
d.text((40, 285), "Identity Number", fill=(70, 70, 70), font=f_lbl)
d.text((40, 315), "61101-1234567-1", fill=(10, 10, 10), font=f_val)
d.text((40, 385), "Date of Birth", fill=(70, 70, 70), font=f_lbl)
d.text((40, 415), "15.05.1992", fill=(10, 10, 10), font=f_val)
im.save(r"${imgPath}")
`;

  try {
    execFileSync('python', ['-c', pyScript], { stdio: 'pipe' });
    const res = await scanCnicImages({ frontFilePath: imgPath });
    assert.equal(res.fullName, 'Imran Ahmed');
    assert.equal(res.fatherOrHusbandName, 'Abdul Rauf');
    assert.equal(res.cnicNumber, '61101-1234567-1');
    assert.equal(res.dateOfBirth, '15/05/1992');
  } finally {
    await terminateTesseractWorker();
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
