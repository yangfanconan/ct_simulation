# Contributing to CT Scanning Simulation System

Thank you for your interest in contributing! This document provides guidelines for contributing to the project.

## 🎯 How Can I Contribute?

### Reporting Bugs

Before creating bug reports, please check existing issues. When creating a bug report, include:

- **Clear title and description**
- **Steps to reproduce** the behavior
- **Expected vs actual behavior**
- **Screenshots** if applicable
- **Environment details** (OS, Godot version, Python version)

**Example:**
```markdown
**Bug**: Reconstruction produces blank images

**Steps to Reproduce:**
1. Add sphere in Design mode
2. Start scan with default parameters
3. Start reconstruction with FBP
4. Result is blank

**Expected:** Reconstructed image should show the sphere
**Actual:** Blank image

**Environment:** macOS 14.0, Godot 4.2, Python 3.11
```

### Suggesting Features

Feature suggestions are welcome! Please provide:

- **Use case**: Why is this feature needed?
- **Proposed solution**: How should it work?
- **Alternatives considered**: Other approaches you've thought about

### Pull Requests

1. Fork the repository
2. Create a branch from `main`:
   ```bash
   git checkout -b feature/amazing-feature
   ```
3. Make your changes
4. Test thoroughly
5. Commit with clear messages:
   ```bash
   git commit -m "feat: add new reconstruction algorithm"
   ```
6. Push to your fork:
   ```bash
   git push origin feature/amazing-feature
   ```
7. Open a Pull Request

## 📋 Code Style

### GDScript

```gdscript
# Use descriptive names
var object_count: int = 0
func calculate_reconstruction() -> Array:
    pass

# Type hints
func process_image(image: Image, threshold: float = 0.5) -> bool:
    pass

# Comments for complex logic
# FBP reconstruction based on Fourier Slice Theorem
# 1. FFT of projections
# 2. Apply ramp filter
# 3. Backprojection
```

### Python

```python
# Follow PEP 8
def calculate_dice_coefficient(prediction: np.ndarray, ground_truth: np.ndarray) -> float:
    """
    Calculate Dice coefficient for evaluation.
    
    Args:
        prediction: Predicted segmentation mask
        ground_truth: Ground truth mask
    
    Returns:
        Dice coefficient (0-1)
    """
    intersection = np.sum(prediction * ground_truth)
    return 2.0 * intersection / (np.sum(prediction) + np.sum(ground_truth))
```

## 🧪 Testing

Before submitting a PR:

1. **Run Python tests**:
   ```bash
   cd python_algorithms
   python3 tests/test_algorithms.py
   ```

2. **Test in Godot**:
   - Import project
   - Run main scene
   - Test affected functionality

3. **Check for errors**:
   - No console errors
   - No memory leaks
   - Proper error handling

## 📝 Pull Request Template

```markdown
## Description
Brief description of changes

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Breaking change
- [ ] Documentation update

## Testing
- [ ] Tests pass
- [ ] Manual testing completed

## Checklist
- [ ] Code follows style guidelines
- [ ] Self-review completed
- [ ] Comments added for complex code
- [ ] Documentation updated
```

## 🙏 Thank You!

Every contribution makes this project better. We appreciate your time and effort!

---

For questions, contact: [your.email@example.com](mailto:your.email@example.com)
