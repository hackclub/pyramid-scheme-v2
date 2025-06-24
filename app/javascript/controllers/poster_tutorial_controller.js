import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [
    "modal", "step", "nextButton", "prevButton", "startButton", 
    "quiz", "quizQuestion", "quizAnswer", "quizResult", "quizScore"
  ]
  
  connect() {
    this.currentStep = 0
    this.steps = this.stepTargets
    this.quizAnswers = []
    this.showCurrentStep()
    
    // Auto-start tutorial if user hasn't completed it
    const tutorialCompleted = this.element.dataset.tutorialCompleted === 'true'
    if (!tutorialCompleted) {
      this.startOnLoad()
    }
  }

  startOnLoad() {
    // Use proper Turbo event to ensure page is fully loaded
    document.addEventListener('turbo:load', () => {
      this.start()
    }, { once: true })
    
    // Fallback for non-Turbo scenarios
    if (document.readyState === 'loading') {
      document.addEventListener('DOMContentLoaded', () => {
        this.start()
      }, { once: true })
    } else {
      this.start()
    }
  }

  start() {
    this.modalTarget.classList.remove("hidden")
    this.currentStep = 0
    this.showCurrentStep()
  }

  next() {
    if (this.currentStep < this.steps.length - 1) {
      this.currentStep++
      this.showCurrentStep()
    } else {
      this.startQuiz()
    }
  }

  prev() {
    if (this.currentStep > 0) {
      this.currentStep--
      this.showCurrentStep()
    }
  }

  showCurrentStep() {
    this.steps.forEach((step, index) => {
      step.classList.toggle("hidden", index !== this.currentStep)
    })
    
    // Update button states
    this.prevButtonTarget.classList.toggle("hidden", this.currentStep === 0)
    this.nextButtonTarget.textContent = this.currentStep === this.steps.length - 1 ? "Take Quiz" : "Next"
  }

  startQuiz() {
    // Hide tutorial steps
    this.steps.forEach(step => step.classList.add("hidden"))
    this.prevButtonTarget.classList.add("hidden")
    this.nextButtonTarget.classList.add("hidden")
    
    // Show quiz
    this.quizTarget.classList.remove("hidden")
    this.showQuizQuestion(0)
  }

  showQuizQuestion(questionIndex) {
    this.quizQuestionTargets.forEach((question, index) => {
      question.classList.toggle("hidden", index !== questionIndex)
    })
  }

  answerQuiz(event) {
    const answer = event.target.dataset.answer === "true"
    const questionIndex = parseInt(event.target.dataset.question)
    
    this.quizAnswers[questionIndex] = answer
    
    // Move to next question or show results
    if (questionIndex < this.quizQuestionTargets.length - 1) {
      this.showQuizQuestion(questionIndex + 1)
    } else {
      this.showQuizResults()
    }
  }

  showQuizResults() {
    // Hide quiz questions
    this.quizQuestionTargets.forEach(question => question.classList.add("hidden"))
    
    // Calculate score
    const correctAnswers = [false, true, false] // Question 1: No (telephone pole), Question 2: Yes (bulletin board), Question 3: No (batch upload)
    const score = this.quizAnswers.reduce((total, answer, index) => {
      return total + (answer === correctAnswers[index] ? 1 : 0)
    }, 0)
    
    this.quizScoreTarget.textContent = `${score}/${correctAnswers.length}`
    
    // Show appropriate result message
    const resultMessages = this.quizResultTargets
    resultMessages.forEach(result => result.classList.add("hidden"))
    
    if (score === correctAnswers.length) {
      resultMessages[0].classList.remove("hidden") // Perfect score
    } else if (score >= Math.ceil(correctAnswers.length / 2)) {
      resultMessages[1].classList.remove("hidden") // Passing score
    } else {
      resultMessages[2].classList.remove("hidden") // Failing score
    }
    
    // Mark tutorial as completed if they got all answers right
    if (score === correctAnswers.length) {
      this.completeTutorial()
    }
  }

  completeTutorial() {
    fetch('/poster_tutorial/complete', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-CSRF-Token': document.querySelector('[name="csrf-token"]').content
      }
    }).then(response => {
      if (response.ok) {
        this.close()
      }
    }).catch(error => {
      console.error('Error completing tutorial:', error)
    })
  }

  retryQuiz() {
    this.quizAnswers = []
    this.quizResultTargets.forEach(result => result.classList.add("hidden"))
    this.showQuizQuestion(0)
  }

  close() {
    this.modalTarget.classList.add("hidden")
  }
}
