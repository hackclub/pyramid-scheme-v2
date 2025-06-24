class PosterTutorialController < ApplicationController
  before_action :require_login

  def complete
    current_user.update!(poster_tutorial_completed: true)
    head :ok
  end
end
