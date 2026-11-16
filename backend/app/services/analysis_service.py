from ..schemas.report import AnalysisResponse, Observation
from ..schemas.session import SessionAnalysisRequest


class SessionAnalysisService:
    """Produces bounded, non-clinical observations from validated summaries."""

    def analyze(self, request: SessionAnalysisRequest) -> AnalysisResponse:
        limitations = self._limitations(request)

        observations = self._observations(request)
        enough_cycles = (
            request.gait_metrics is not None
            and request.gait_metrics.detected_cycle_count >= 3
            and request.session_duration_seconds >= 5
            and not any(any(term in flag.casefold() for term in (
                "invalid", "out of order", "interrupted", "gaps in", "measurement limit", "too few", "too short"
            )) for flag in request.data_quality_flags)
        )
        if request.data_source == "simulated":
            status = "demonstration_only"
        elif not enough_cycles:
            status = "insufficient_data"
            limitations.append(
                "At least three detected cycles and five seconds are needed for a pattern observation."
            )
        else:
            status = "pattern_observation"

        if status == "insufficient_data":
            uncertainty = "The available session is not sufficient for a meaningful pattern observation."
        elif status == "demonstration_only":
            uncertainty = "This is an offline demonstration explanation from simulated data."
        else:
            uncertainty = "This is a non-clinical pattern observation with no trained ML or diagnostic model."
        return AnalysisResponse(
            data_source=request.data_source,
            assessment_status=status,
            uncertainty=uncertainty,
            observations=observations,
            limitations=limitations,
            safe_next_steps=[
                "Use repeated sessions with consistent sensor placement before comparing trends.",
                "Discuss persistent symptoms or concerns with a qualified clinician or physiotherapist.",
            ],
        )

    def _limitations(self, request: SessionAnalysisRequest) -> list[str]:
        """Collapse overlapping simulator/calibration wording into one warning."""
        limitations: list[str] = []
        for flag in request.data_quality_flags:
            normalized = flag.casefold()
            if "simulated" in normalized or "normalized" in normalized or "calibrated pressure" in normalized:
                continue
            if flag not in limitations:
                limitations.append(flag)
        if request.data_source == "simulated":
            limitations.append(
                "Simulated data: this demonstration uses normalized load indices, not a real sensor measurement or calibrated pressure."
            )
        elif request.pressure_unit_status == "normalized_load_index":
            limitations.append(
                "Measurements are normalized load indices, not calibrated pressure units."
            )
        return limitations

    def _observations(self, request: SessionAnalysisRequest) -> list[Observation]:
        observations = [
            Observation(
                kind="measured_observation",
                message=(
                    f"The summary contains {len(request.zone_summaries)} normalized sensor-zone measurements "
                    f"over {request.session_duration_seconds:.1f} seconds."
                ),
            )
        ]
        if request.gait_metrics is not None:
            observations.append(
                Observation(
                    kind="measured_observation",
                    message=(
                        f"{request.gait_metrics.detected_cycle_count} candidate loading cycles were detected "
                        "by the local signal-analysis engine."
                    ),
                )
            )
        baseline = request.baseline_comparison
        if baseline is not None and baseline.mean_load_percent_difference is not None:
            direction = "higher" if baseline.mean_load_percent_difference > 0 else "lower"
            observations.append(
                Observation(
                    kind="statistical_deviation",
                    message=(
                        f"Mean normalized load was {abs(baseline.mean_load_percent_difference):.1f}% {direction} "
                        f"than the available personal reference ({baseline.baseline_session_count} sessions)."
                    ),
                )
            )
        return observations
