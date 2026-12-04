const AppError = require('../utils/AppError');

function formatZodIssues(issues, fallbackField) {
  return issues.map((issue) => ({
    field: issue.path.length > 0 ? issue.path.join('.') : fallbackField,
    message: issue.message,
  }));
}

/**
 * Validates req[target] (body, query, or params) against a Zod schema.
 */
function validate(schema, target = 'body') {
  return (req, _res, next) => {
    const result = schema.safeParse(req[target]);

    if (!result.success) {
      const errors = formatZodIssues(result.error.issues, target);
      return next(new AppError('Validation failed', 400, errors));
    }

    req.validated = { ...(req.validated || {}), [target]: result.data };
    if (target === 'body') {
      req.body = result.data;
    }

    return next();
  };
}

module.exports = validate;
